#!/bin/bash
# tests/canonical-sdlc-evidence-gate.test.sh — the evidence gate, shard 1 of 2; its helpers are in
# tests/canonical-sdlc-evidence-gate.prelude.sh.

set -euo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/canonical-sdlc-evidence-gate.prelude.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/bash-walls-world.sh"

# The wall runs inside hooks/bash-walls.sh.
HOOK="${BIONIC_HOOKS_DIR}/bash-walls.sh"


section "Section 1: Non-commit commands pass through"

h1=$(make_home)
eg_page "$h1" 5 > /dev/null

expect_allow "ls command — not a commit" "$h1" "ls /tmp"
expect_allow "git status — not a commit" "$h1" "git status"
# A feature branch: protect-main, in the same process, refuses a push to main.
expect_allow "git push — not a commit" "$h1" "git push origin feature/x"
# The database wall reads the upper-cased text, each statement apart, and a keyword only before its object.
expect_block "DB1: a table dropped in lower case through a client" "$h1" "psql -c 'drop table t'" "DROPs"
expect_block "DB2: an unbounded delete as a second statement" "$h1" "psql -c 'delete from t where id=1; delete from t'" "WHERE"
expect_allow "DB3: prose naming a client and a bare drop word" "$h1" "echo 'psql notes: the index was dropped'"

# fails-when: the branch check reads the session's folder, not the tree the push runs in, so a push from a
# feature-branch tree is refused (PU-1, PU-2) and an unsure place in that tree admitted (PU-6); the destination or
# force check dropped (PU-3, PU-5); or the branch refusal names a move the same wall refuses (PU-7, PU-8).

section "§PUSH: the push wall reads the branch of the tree it runs in"

pu_h=$(make_home); pu_t=$(bw_push_tree "$pu_h" feat/x)
pu() {  # <label> <0|2> <the session's folder> <command> -> one verdict, the refusal's text in PU_SAID
  run_hook_with_project "$pu_h" "$3" "$4"; PU_SAID="$HOOK_STDERR $HOOK_VSTDERR"
  if [ "$HOOK_EXIT" -eq "$2" ] && { { [ "$2" -eq 0 ] && [ -z "$HOOK_STDERR" ]; } || { [ "$2" -ne 0 ] && eg_e1_check; }; }; then ok "$1"
  else no "$1" "want exit $2; got exit=$HOOK_EXIT line='$HOOK_STDERR'"; fi
}
pu_fix() { printf '%s\n' "$PU_SAID" | sed -n 's/.*\(git -C [^ ]* push origin [^ )]*\).*/\1/p' | head -1; }
pu "PU-1 a push from the tree, the session's folder the main checkout, is admitted" 0 "$pu_h" "cd $pu_t && git push origin feat/x"
pu "PU-2 …and so is git -C <tree> push" 0 "$pu_h" "git -C $pu_t push"
pu "PU-3 a push to main from the tree is refused" 2 "$pu_h" "cd $pu_t && git push origin main"
pu "PU-4 a bare push in the main checkout is refused" 2 "$pu_h" "git push"
pu_said="$(pu_fix)"
pu "PU-5 a forced push from the tree is refused" 2 "$pu_h" "git -C $pu_t push --force"
pu "PU-6 a push whose place is unsure is refused, the session's folder the tree" 2 "$pu_t" 'cd "$(git rev-parse --show-toplevel)/.." && git push'
expect_eq "PU-7 both refusals name a push from a tree on its own branch (the reader proved)" \
  "git -C <tree> push origin <branch>|git -C <tree> push origin <branch>" "$pu_said|$(pu_fix)"
pu_cmd="${pu_said:-git push}"; pu_cmd="${pu_cmd/<tree>/$pu_t}"
pu "PU-8 …and that push, its tree and branch filled, is admitted" 0 "$pu_h" "${pu_cmd/<branch>/feat/x}"


section "Section 2: Commit with no canonical-sdlc state — allowed"

h2=$(make_home)

h2b=$(mktemp -d); cleanup_dirs+=("$h2b")
expect_allow "no plans dir at all — allow commit" "$h2b" 'git commit -m "x"'

h2c=$(make_home)
write_plan "$h2c" "# regular plan
Some content.
No SDLC State section here." > /dev/null

section "Section 2b: a plan declares 15; one at 14 on disk is a document; the two gates agree"

# Bound: the session's binding is how a page at 13 reaches the commit.
h2v=$(make_home)
bound_marker "$h2v" "$EG_SID" "$(write_plan "$h2v" "${FM/version: 14/version: 13}
## SDLC State
current: 4" v.plan.md)"
expect_block "a plan at 13 is refused, the fix naming the version a plan is written at" "$h2v" 'git commit -m "x"' "set 'canonical_sdlc_version: 15'"
h2s=$(make_home)
bound_marker "$h2s" "$EG_SID" "$(write_plan "$h2s" "${FM/version: 14/version: 13}
# a plan" s.plan.md)"
expect_block "a bound plan at 13 with no state section is refused at the commit too, on its version alone" "$h2s" 'git commit -m "x"' "canonical_sdlc_version: '13'"
for v in 13 14 15; do
  h=$(make_home); git -C "$h" init -q; p=$(write_plan "$h" "${FM/version: 14/version: $v}
## SDLC State
current: 4" "v$v.plan.md"); bound_marker "$h" "$EG_SID" "$p"; run_hook "$h" 'git commit -m "x"'
  w=$(jq -n --arg p "$p" --arg c "$(cat "$p")" --arg s "$EG_SID" '{session_id: $s, hook_event_name: "PreToolUse", tool_name: "Write", tool_input: {file_path: $p, content: $c}}' \
    | HOME="$h" CLAUDE_CODE_SESSION_ID="$EG_SID" bash "${BIONIC_HOOKS_DIR}/canonical-sdlc-governing-skill.sh" 2>&1 >/dev/null | grep -c 'unsupported version' || true)
  case "$v" in 13) expect_eq "the write hook refuses 13 for its version" 1 "$w" ;; 14) expect_eq "the write hook says nothing of a plan at 14 on disk" 0 "$w" ;; esac
  expect_eq "the write hook and the commit gate agree on version $v" "$w" "$(grep -c 'unsupported sdlc version' <<< "$HOOK_STDERR" || true)"
done
p=$(plan_fixture --current 5 "$EG_PF_DIR/plans/epic-99-fixture/wave-015.plan.md" wave "$(eg_pf_row T1 dw active)")
expect_eq "plan_fixture writes the version alone, and the row's dispatch in its log" "1|state=dispatched" \
  "$(grep -c -e '^canonical_sdlc_version: 15$' -e '^## SDLC State' "$p")|$(bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$p" status T1 | head -1)"
# fails-when: a log whose newest step is no number is refused naming a state section, which the write hook refuses on
# a page at 15.
hst=$(make_home); git -C "$hst" init -q; bound_marker "$hst" "$EG_SID" "$(eg_page "$hst" 4 'run/v1|ev=step|n=T4|at=2026-10-24T00:00:00Z')"
expect_block "a log whose newest step is T4 is refused, naming the verb that records a step" "$hst" 'git commit -m "x"' "session-poker.sh current <N>"
expect_absent "…and no state section" "SDLC State" "$HOOK_VSTDERR"

# fails-when: a criterion is owed at a step other than its task's (9o), a dash or a missing column names a step
# (9o, 9q), the close settles one it does not measure (9p), or the deferral outlives its owing step (9k, 9l).

section "Section 9: a criterion is owed at the step whose task proves it"

ow_ask() {  # <plan> <function> [args…] -> what the function prints, then `rc=<n>`
  bash -c 'L="$1"; shift; . "$L/root.sh" && . "$L/run.sh" && . "$L/units.sh" && . "$L/walls.sh" >/dev/null 2>&1 || exit 9
    PLAN="$1"; RIGOR="$(plan_frontmatter_get "$1" rigor)"; shift; "$@"; echo "rc=$?"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$@"
}
ow_h15="$(make_home)"; ow_15="$ow_h15/.bionic/docs/plans/epic-01-x/wave-01-x.plan.md"; mkdir -p "${ow_15%/*}" "$ow_h15/.bionic/docs/record/wave-01-x"
ow_page15() {  # <Task column: yes|no> -> the page at 15, T1 landed in its log
  local h=' Task |' s='---|' x c
  [ "$1" = yes ] || { h=''; s=''; }
  printf -- '---\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\n---\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
  printf '| T1 | 4 | build | the build | — | 30 | REQ-1 | a.sh | — |\n| T7 | 7 | doc | the release | — | 10 | REQ-1 | CHANGELOG.md | — |\n| T9 | 9 | close | the close | — | 10 | REQ-1 | — | — |\n'
  printf '\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |%s\n|---|---|---|---|---|---|%s\n' "$h" "$s"
  for x in "AC-2|T9" "AC-3|T1" "AC-4|T7" "AC-5|9" "AC-6|T1, T9" "AC-7|—"; do c=" ${x#*|} |"; [ "$1" = yes ] || c=''
    printf '| REQ-1 | a suite | %s | live | `bash payload/hooks/session-poker.sh landing-report --hand-holds` at the close | above zero |%s\n' "${x%%|*}" "$c"; done
}
ow_owe15() { local a; for a in AC-2 AC-3 AC-4 AC-5 AC-6 AC-7; do printf '%s:%s:%s ' "$a" "$(ow_ask "$ow_15" matrix_owing_step "$ow_15" "$a" | head -1 | sed 's/^rc=.*//')" "$(ow_ask "$ow_15" matrix_owing_open "$ow_15" "$a" | head -1 | sed 's/^rc=.*//')"; done; }
ow_page15 yes > "$ow_15"
printf 'run/v1|ev=published|row=T1|commit=%s|kind=queue|by=-|why=-|at=2026-11-01T00:00:01Z\n' "$EG_HEAD" > "$(run_log "$ow_15")"
expect_eq "9o at 15 each criterion is owed at the step of the task its Task cell names, open while that task is not landed; a dash names none" \
  "AC-2:9:yes AC-3:4: AC-4:7:yes AC-5:9: AC-6:9:yes AC-7:: " "$(ow_owe15)"
expect_eq "9p …so the close settles the criteria owed at 9 whose eval is its measure, and the advance to 8 owes those owed before it and none of these" \
  "AC-2 AC-5 AC-6|AC-3 AC-4 AC-7" "$(ow_ask "$ow_15" matrix_close_rows "$ow_15" | /usr/bin/grep -v '^rc=' | paste -sd' ' -)|$(ow_ask "$ow_15" matrix_unruled "$ow_15" 8 | /usr/bin/grep -v '^rc=' | paste -sd' ' -)"
ow_page15 no > "$ow_15"
expect_eq "9q a page at 15 with no Task column owes every criterion at no particular step, as before the column" \
  "AC-2:: AC-3:: AC-4:: AC-5:: AC-6:: AC-7:: " "$(ow_owe15)"
ow_p9="$(eg_page "$(make_home)" 9)"
ow_p9d="$(eg_page "$(make_home)" 9 'run/v1|ev=step|n=9|delivered=2026-10-24T00:00Z wave-01|at=2026-10-24T00:00:00Z')"
expect_eq "9k a row owed at 9 is deferred while the run is open, and owed once its step 9 carries delivered:" \
  "rc=0|rc=1" "$(ow_ask "$ow_p9" matrix_row_deferred "$ow_p9" 9 9 pending | tail -1)|$(ow_ask "$ow_p9d" matrix_row_deferred "$ow_p9d" 9 9 pending | tail -1)"
expect_eq "9l a discharged row is never deferred, and a pending one is before its step" "rc=1|rc=0" \
  "$(ow_ask "$ow_p9" matrix_row_deferred "$ow_p9" 9 6 discharged | tail -1)|$(ow_ask "$ow_p9" matrix_row_deferred "$ow_p9" 9 6 pending | tail -1)"

# fails-when: a discharged criterion admitted with no walk proof (26a), a walk proof naming an absent record admitted
# (26c), or a walk proof the run's log holds not read as the walk (26d).

section "Section 26: the walk gate reads the walk"

wg_home() {  # [<record the walk proof names>] -> a sandbox at 15, current 5, the walk owed and its criterion discharged
  local h p; h=$(make_home); eg_head_repo "$h"; mkdir -p "$h/.bionic/docs/record/w"
  printf 'verdict: confirmed\n\n| AC | verdict | why |\n|---|---|---|\n| AC-1.1 | CONFIRMED | drove it |\n' > "$h/.bionic/docs/record/w/walk.md"
  p=$(eg_page "$h" 5 "run/v1|ev=proof|kind=regression|head=$EG_HEAD|evidence=record/floor.log|at=2026-10-24T00:00:00Z" \
    "run/v1|ev=proof|ac=AC-1.1|evidence=record/generic-evidence.md|at=2026-10-24T00:00:01Z" \
    ${1:+"run/v1|ev=proof|kind=walk|head=$EG_HEAD|evidence=record/w/$1|at=2026-10-24T00:00:02Z"})
  awk '!/^walk: exempt$/' "$p" > "$p.t" && mv "$p.t" "$p"; seal_fixture "$p"; printf '%s' "$h"
}
expect_block "26a a discharged criterion with no walk proof is refused for the walk" "$(wg_home)" 'git commit -m "x"' "no walk recorded"
expect_block "26c a walk proof naming an absent record is refused for it" "$(wg_home other.md)" 'git commit -m "x"' "record/w/other.md"
expect_allow "26d a walk proof the run's log holds is the walk, its record's AC identifiers its verdicts" "$(wg_home walk.md)" 'git commit -m "x"'

# fails-when: a run bound to an epic at 15 is refused for the header's wave when its spec stands (27a), is admitted
# with no spec (27b), or a wave's plan, asked beside it, stops owing the requirements file it names (27c, 27d).

section "Section 27: a bound epic at 15 owes its spec"

ep_home() {  # [spec: yes|no] -> a sandbox whose one plan is an epic at 15, current 3, Step 2's approval in its log
  local h p d o n; h=$(make_home); eg_head_repo "$h"
  p=$(eg_page "$h" 3 'run/v1|ev=approval|key=step2|by=fixture|said=approved|at=2026-10-04T00:30:00Z'); d="${p%/plans/*}"
  mkdir -p "$d/specs/epic-99-fixture"; o="$(run_log "$p")"
  rm -f "$d/specs/epic-99-fixture/wave-01-fixture".*
  awk '/^wave: / { next } /^rigor: / { $0 = "rigor: double" } /^scale: / { $0 = "scale: epic" } /^multi_agent: / { $0 = "multi_agent: true" } { print }' "$p" > "${p%/*}/epic.plan.md" && rm "$p"
  n="$(run_log "${p%/*}/epic.plan.md")"; mkdir -p "${n%/*}"; mv "$o" "$n"
  [ "${1:-yes}" = no ] || printf '# epic spec\n' > "$d/specs/epic-99-fixture/epic.spec.md"
  printf '%s' "$h"
}
expect_allow "27a an epic at 15, current 3, its spec standing and Step 2 approved, commits" "$(ep_home yes)" 'git commit -m "x"'
expect_block "27b …and with its spec gone is refused for that file, named" "$(ep_home no)" 'git commit -m "x"' "owed at 15: Step 1's requirements: specs/epic-99-fixture/epic.spec.md"
wv_home() {  # [requirements: yes|no] -> a wave at 15, current 3, rigor double, multi_agent true, Step 2 approved
  local h p; h=$(make_home); eg_head_repo "$h"
  p=$(eg_page "$h" 3 'run/v1|ev=approval|key=step2|by=fixture|said=approved|at=2026-10-04T00:30:00Z')
  sed -i '' -e 's/^rigor: .*/rigor: double/' -e 's/^multi_agent: .*/multi_agent: true/' "$p"; seal_fixture "$p"
  [ "${1:-yes}" = yes ] || rm -f "${p%/plans/*}/specs/epic-99-fixture/wave-01-fixture.requirements.md"
  printf '%s' "$h"
}
expect_allow "27c a wave at 15, rigor double, its requirements file standing, commits" "$(wv_home yes)" 'git commit -m "x"'
expect_block "27d …and with that file gone is refused for it, named as before" "$(wv_home no)" 'git commit -m "x"' "owed at 15: Step 1's requirements: specs/epic-99-fixture/wave-01-fixture.requirements.md"

# fails-when: an unknown tier (28b), blanks (28c), a live N/A (28d) or a `..` path (28e) is admitted, or a sound cell
# refused (28a); a run past its card whose criterion lost its Fails when (28f) or whose design lost its table (28g) is
# verified at Step 5.

section "Section 28: a criterion's cells are read in the shell"

mc_home() {  # <test type> <evidence> -> 26d's sandbox, its criterion of that type and newest evidence
  local h p; h=$(wg_home walk.md); p="$h/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
  printf 'run/v1|ev=proof|ac=AC-1.1|evidence=%s|at=2026-10-24T00:00:03Z\n' "$2" >> "$(plan_fixture_log "$p")"
  sed -i '' "s/| AC-1\.1 | hermetic |/| AC-1.1 | $1 |/" "$p"; seal_fixture "$p"; printf '%s' "$h"
}
mc_block() { expect_block "28$1" "$(mc_home "$2" "$3")" 'git commit -m "x"' "$4"; }  # <id and label> <type> <evidence> <words>
expect_allow "28a a cell naming a file under record/ is admitted" "$(mc_home hermetic record/generic-evidence.md)" 'git commit -m "x"'
mc_block "b an unknown test type is refused" bogus record/generic-evidence.md "the plan's criteria cannot be verified"
mc_block "c blanks are refused" hermetic '  ' "evidence is blank"
mc_block "d a live N/A is refused" live N/A "evidence n/a"
mc_block "e a path climbing out is refused" hermetic record/../x.md "climbs out of record/"
mc_edit() {  # <sed script> -> 26d's sandbox, its plan edited by the script
  local h p; h=$(wg_home walk.md); p="$h/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
  sed -i '' "$1" "$p"; seal_fixture "$p"; printf '%s' "$h"
}
expect_block "28f a criterion whose Fails when cell is emptied after the card is refused at Step 5" "$(mc_edit 's/| the fixture is wrong |/| — |/')" 'git commit -m "x"' "the plan's criteria cannot be verified"
expect_block "28g …and so is a design whose test table is gone" "$(mc_edit '/^## Test design$/,$d')" 'git commit -m "x"' "the plan's criteria cannot be verified"

# fails-when: a read served from the gate's hold (lib/plan-read.sh `plan_read_hold`) answers otherwise than the parse
# of the file (HP-1), the held header and line reads start a program (HP-2), or a page saved with CR alone is judged
# otherwise than with LF (HP-3).

section "§HELD-PLAN: the gate's held plan is read as its file"

pr_reads() {  # <plan> [hold] [PATH] -> each read the gate's readers make of the plan, and its exit; held when asked
  bash -c '. "$1/plan-read.sh" || exit 9; p="$2"; [ -z "$3" ] || plan_read_hold "$p" || exit 8; [ -z "$4" ] || PATH="$4"
    for k in "" canonical_sdlc_version goals absent; do plan_read_header "$p" "$k"; echo "rc=$?"; done
    plan_read_headed "$p"; echo "rc=$?"; _plan_read_lines "$p"; echo "rc=$?"
    [ -z "$4" ] || exit 0
    plan_read_header "$p" goals all; echo "rc=$?"; plan_read_rows "$p" Tasks; echo "rc=$?"; plan_read_heading "$p" "Tasks|Test design"; echo "rc=$?"; plan_read_faults "$p"; echo "rc=$?"' \
    _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$1" "${2:-}" "${3:-}"
}
pr_page() {  # <home> <lf|crlf|cr> -> its page, a key written twice, saved with those line ends and sealed
  local p="$1/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
  awk -v e="$2" 'NR == 2 { print "goals: one"; print "goals: \"two\"" } { printf "%s%s", $0, (e == "lf" ? "\n" : e == "crlf" ? "\r\n" : "\r") }' "$p" > "$p.t" \
    && mv "$p.t" "$p" && seal_fixture "$p"; printf '%s' "$p"
}

for e in lf crlf cr; do
  pr_p="$(pr_page "$(wg_home walk.md)" "$e")"; pr_plain="$(pr_reads "$pr_p")"
  expect_contains "HP-1 ($e) the parse reads the version and the key written twice (the reader proved)" \
    "canonical_sdlc_version=15"$'\n'"rc=0"$'\n'"goals=one"$'\n'"rc=0" "$pr_plain"
  expect_contains "HP-1 ($e) …and the key written twice is read whole when every line is asked" "goals=one"$'\n'"goals=two" "$pr_plain"
  expect_eq "HP-1 ($e) every read served from the hold is the parse of the file" "$pr_plain" "$(pr_reads "$pr_p" hold)"
  expect_eq "HP-2 ($e) the held header and line reads start no program" \
    "$(printf '%s\n' "$pr_plain" | awk '{ print } /^rc=/ && ++n == 6 { exit }')" "$(pr_reads "$pr_p" hold /nonexistent)"
done
expect_allow "HP-3 a page saved with CR alone is admitted as its LF twin is" "$(h="$(wg_home walk.md)"; pr_page "$h" cr >/dev/null; printf '%s' "$h")" 'git commit -m "x"'

section "MERGE-TARGET: at Step 8 the gate logs a plan and its epic naming two branches"
# fails-when: the check is not asked of a page at 15 at Step 8, or reads a branch other than the plan's and the epic's headers.
mt_gate() {  # <home> <epic's branch> -> <the gate's audit lines for the plan: yes|no>|<merge-target finding>
  local h="$1" p a; git -C "$h" init -q; p="$(eg_page "$h" 8)"
  printf -- '---\ncanonical_sdlc_version: 15\nintegration-branch: %s\n---\n# epic\n' "$2" > "${p%/*}/epic.plan.md"
  awk 'NR == 1 { print; print "integration-branch: main"; next } { print }' "$p" > "$p.b" && mv "$p.b" "$p"
  seal_fixture "$p" "$(plan_fixture_log "$p")"; bound_marker "$h" "$EG_SID" "$p"; run_hook "$h" 'git commit -m "x"'
  a="$(cat "$h"/.claude/logs/*/sdlc-audit.md 2>/dev/null || true)"
  printf '%s|%s\n' "$(grep -q 'evidence-gate ' <<< "$a" && echo yes || echo no)" \
    "$(sed -n "s/.* merge-target: \(plan integration-branch .*\) (.*/\1/p" <<< "$a" | tail -1)"
}
expect_eq "BA6 a plan at 15 and its epic naming one branch: the gate reads them at Step 8 and logs no merge-target finding" \
  "yes|" "$(mt_gate "$(make_home)" main)"
expect_eq "BA7 …naming two, it logs the finding with both" \
  "yes|plan integration-branch 'main' != epic 'epic-99-fixture' integration-branch 'trunk'" "$(mt_gate "$(make_home)" trunk)"

section "§OUTSIDE-COMMIT: a quoted parenthesis is no subshell, and another repository's commit has one form both walls take"
# fails-when: quoted text is read as shell (OC-1); a quote that can run a command, stays open or pairs otherwise in the
# shell is set aside (OC-2); or a refusal names no command, or one a wall refuses (OC-3 to OC-6).
oc_h=$(make_home); git -C "$oc_h" init -q; eg_page "$oc_h" 5 >/dev/null; eg_autobind "$oc_h"
oc_o="$(mktemp -d)"; cleanup_dirs+=("$oc_o"); oc_o="$(cd "$oc_o" && pwd -P)/a (b)"; git init -q "$oc_o"
roster_row_fixture session="$EG_SID" agent_id=areader subagent_type=bionic:researcher > "$oc_h/.bionic/tmp/roster-$EG_SID.state"
oc() {  # <label> <exit> <words> <command> [<agent id>] -> the call's exit and words; OC_SAID the words
  local rc=0
  OC_SAID="$(jq -n --arg c "$4" --arg d "$oc_h" --arg s "$EG_SID" --arg a "${5:-}" '{session_id: $s, cwd: $d, hook_event_name: "PreToolUse",
    tool_name: "Bash", tool_input: {command: $c}} + (if $a == "" then {} else {agent_id: $a, agent_type: "bionic:researcher"} end)' \
    | HOME="$oc_h" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$EG_SID" bash "$HOOK" 2>&1 >/dev/null)" || rc=$?
  case "$rc $OC_SAID" in "$2 "*"$3"*) ok "$1" ;; *) no "$1" "want $2 '$3'; got $rc '$OC_SAID'" ;; esac
}
oc_in="is outside the engaged"; oc_no="cannot place this outside commit"; oc_c="git -C '$oc_o' commit -m"
for c in '"fix (a; b)"' "'fix (a; \$(b) \`c\`)'" $'"say \\"(a)\\"\nb | c"' "it\\'s'(a)'"; do
  oc "OC-1 admitted: -m $c" 0 "$oc_in" "$oc_c $c"
done
for c in '"$(id)"' '"`id`"' '"fix (a' "a && (id)" "\$'a\\'' && (id) 'b'" $'a # it\'s\n(id) \'b\'' \
  $'a -F - <<E\ngit it\'s\nE\n(id) \'b\'' $'a "$["\'"]"\n(id)\n\'\'' "a; 'id'" \
  "a; cd () (:)" "a; git -c alias.z='!id' z" "a; git -c include.path=x z" "a; printf '-v' x a"; do
  oc "OC-2 refused: -m $c" 2 "$oc_no" "$oc_c $c"
done
oc_f="$(sed -n 's/.*\(cd .* && git commit -F <message file>\).*/\1/p' <<< "$OC_SAID")"; oc_f="${oc_f/<message file>//tmp/m}"
oc "OC-3 the refusal's command, its file filled, passes" 0 "$oc_in" "$oc_f"
oc "OC-4 …and for an agent whose role never commits" 0 "$oc_in" "$oc_f" areader
oc "OC-5 that agent's commit here is refused" 2 "never commits" "git commit -F /tmp/m" areader
oc "OC-6 …and its git -C there, naming the form" 2 "cd <absolute dir> && git commit -F <message file>" "$oc_c a" areader
git init -q "${oc_o%/*}"; nl=$'\n'; n=0
while IFS= read -r c; do
  n=$((n + 1)); c="${c//@U/cd ${oc_o%/*}}"; c="${c//@C/cd $oc_h}"; c="${c//|/$nl}${nl}git commit -m x"
  oc "OC-7 judged here: $c" 2 "a fact this step owes" "$c"
  oc "OC-7 …for that agent" 2 "never commits" "$c" areader
done < <(sed -n "/<<'QL'\$/,/^QL\$/{//!p;}" "$(dirname "$0")/placement.test.sh")
expect_eq "OC-7 every case of §QUOTE-LINES was put" 9 "$n"

section "§UNJUDGED: a commit no wall admitted is named, and ready and the wall refuse while it stands"
# fails-when: the recorder writes no record (UJ-1); the wall writes no admit, so a judged commit is named (UJ-1); ready
# or the next commit admitted over one (UJ-2, UJ-3); a bypass naming it leaves it standing (UJ-4).
LL_HERE="$(cd "$(dirname "$0")" && pwd -P)"; ll_plan() { printf '%s/.bionic/docs/plans/epic-x/wave-x.plan.md' "$1"; }
. "$LL_HERE/lib/world.sh"; . "$LL_HERE/lib/landing-world.sh"; ll_carrier_env
uj_r="$(ll_world)"; ll_launch "$uj_r" T1 a.test.sh; uj_t="$uj_r/.worktrees/T1"; uj_p="$(ll_plan "$uj_r")"; uj_l="$(run_log "$uj_p")"
# The base the gate owes at Step 4, so the wall admits a commit in the tree.
awk -v h="$(git -C "$uj_r" rev-parse wave/x)" '{ print } /^working-branch:/ { print "base-sha: " h }' "$uj_p" > "$uj_p.n" \
  && mv "$uj_p.n" "$uj_p" && seal_fixture "$uj_p" "$uj_l"
uj_call() {  # <hook> <event> <id>: the call `git commit -qm <id>` in the row's tree, as the host hands it
  jq -nc --arg e "$2" --arg i "$3" --arg d "$uj_t" --arg s "$WORLD_SID" '{session_id: $s, hook_event_name: $e,
    tool_name: "Bash", tool_use_id: $i, tool_input: {command: ("git commit -qm " + $i)}, cwd: $d}' \
    | ( cd "$uj_t" && CLAUDE_PROJECT_DIR="" bash "$BIONIC_HOOKS_DIR/$1" )
}
uj_wall() {  # <id> -> the wall's words and exit on a commit, asked again while it answers late, as its words say
  local n out rc
  for n in 1 2 3; do out="$(uj_call bash-walls.sh PreToolUse "$1" 2>&1)"; rc=$?; case "$out" in *"command late"*) ;; *) break ;; esac; done
  printf '%s' "$out"; return "$rc"
}
uj_commit() {  # <id> [walled] -> the commit, the wall asked first when walled
  [ -z "${2:-}" ] || uj_wall "$1" >/dev/null
  git -C "$uj_t" commit -q --allow-empty -m "$1" && uj_call execution-recorder.sh PostToolUse "$1" >/dev/null 2>&1
  git -C "$uj_t" rev-parse HEAD
}
uj_j="$(uj_commit tu-judged walled)"; uj_c="$(uj_commit tu-cut)"
expect_eq "UJ-1 the commit made past a cut wall is the one named unjudged, the judged one ($uj_j) not" "$uj_c" \
  "$(sed -n 's/.*|ev=hand|what=commit-unjudged|commit=\([0-9a-f]*\)|.*/\1/p' "$uj_l")"
expect_contains "UJ-2 ready refuses, naming it" "unjudged commit $uj_c" \
  "$(cd "$uj_t" && bash "$BIONIC_SCRIPTS_DIR/payload/scripts/spawn-worktree.sh" ready 2>&1)"
expect_contains "UJ-3 the next commit is refused, naming it" "unjudged commit $uj_c" "$(uj_wall tu-next)"
( cd "$uj_r" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" bypass "unjudged commit $uj_c" --why "read by hand" ) >/dev/null 2>&1
uj_admits() {  # <id> -> `<exit> admitted|denied`
  local o rc; o="$(uj_wall "$1")"; rc=$?
  case "$o" in *'"deny"'*) echo "$rc denied" ;; *) echo "$rc admitted" ;; esac
}
expect_eq "UJ-4 …and once a bypass names it, the wall admits the next" "0 admitted" "$(uj_admits tu-after)"

finish
