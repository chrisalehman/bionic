#!/bin/bash
# tests/close-out-1.test.sh — payload/scripts/close-out.sh, part 1: 0 to E2E. Helpers: tests/close-out.prelude.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/close-out.prelude.sh"

section "0 — the script exists, parses, and refuses an unusable call"

expect_eq "0a: close-out.sh is on disk" "yes" "$([ -r "$SCRIPT" ] && echo yes || echo no)"
expect_eq "0b: close-out.sh parses" "yes" \
  "$(bash -n "$SCRIPT" 2>/dev/null && echo yes || echo no)"

# Asserted, not assumed: a failure of the sandbox guard is invisible in the results.
expect_eq "0e: the sandbox guard refuses an EMPTY fixture path" "1" \
  "$( ( in_fixture "" ) >/dev/null 2>&1; echo $? )"
expect_eq "0f: …and one outside the sandbox (this repository)" "1" \
  "$( ( in_fixture "$REPO_ROOT" ) >/dev/null 2>&1; echo $? )"
expect_eq "0g: …while a real fixture path is entered" "0" \
  "$( ( in_fixture "$SB_HOME" ) >/dev/null 2>&1; echo $? )"

P0="$(co_fixture p0)"; advance_to "$P0" 8
run_close "$P0" "fly"
expect_eq "0c: an unknown verb exits 2" "2" "$CO_RC"
expect_eq "0d: …and says which verbs there are" "yes" "$(contains "$CO_OUT" "check")"

ROWS04="| T1 | 4 | build | fixture writer one | implementor | — | 10 | AC-1 | file.txt | active | 04-T1 |
| T2 | 4 | build | fixture writer two | implementor | — | 10 | AC-1 | file.txt | active | 04-T2 |"

P0H="$(mk_census_fixture p0h "w51/04-fixit" "$ROWS04")"; advance_to "$P0H" 8
mk_census_branch "$P0H" wt/04-T1
mk_census_branch "$P0H" wt/04-T2
mk_census_branch "$P0H" wt/99-x   # a foreign branch — no row of this plan names it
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
mk_task_scale_fixture() {
  local name="$1" working="$2" p
  p="$(mk_census_fixture_nowt "$name" "$working" "$ROWS_NOWT")"; advance_to "$p" 8
  sed -i.bak 's/^scale: wave$/scale: task/' "$p/$PLAN_REL" && rm -f "$p/$PLAN_REL.bak"; seal_fixture "$p/$PLAN_REL" "$p/$LOG_REL"
  (
    in_fixture "$p" || exit 1
    git checkout -q -b "$working"
    printf 'late fix\n' >> file.txt
    git commit -q -am "late fix" >/dev/null 2>&1
    git checkout -q main
    git merge -q --no-ff -m "merge fix" "$working" >/dev/null 2>&1
  )
  plant_facts "$p"
  printf '%s\n' "$p"
}

PAB="$(mk_task_scale_fixture pab "fixit/x")"
expect_eq "AB0: the fixture really is task-scale (so a pass here is not the wave refusal's absence)" "yes" \
  "$(grep -q '^scale: task$' "$PAB/$PLAN_REL" && echo yes || echo no)"
run_close "$PAB" check
expect_eq "AB1: check on fixit/x is not refused" "0" "$CO_RC"
expect_eq "AB2: …prints no shape refusal" "no" "$(contains "$CO_OUT" "shaped")"
expect_eq "AB3: …and says its census is empty by name" "yes" "$(contains "$CO_OUT" "census: no registered trees")"
run_close "$PAB" run
expect_eq "AB4: run on fixit/x closes with rc 0" "0" "$CO_RC"
expect_eq "AB5: …prints no shape refusal" "no" "$(contains "$CO_OUT" "shaped")"

# The fixture has no remote, so the integration branch read is the local main.
# fails-when: run closes, or a row is landed as merged, while fix/x is not reachable from main; or close-out moves main.
PPR="$(mk_task_pr_fixture ppr "fix/x")"
PPR_MAIN="$(git -C "$PPR" rev-parse main)"
expect_eq "PR0: the fixture's fix/x is not reachable from main (so the hold is what is read)" "no" \
  "$(git -C "$PPR" merge-base --is-ancestor fix/x main && echo yes || echo no)"
run_close "$PPR" check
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

section "1 — AC-4.1: run performs the tail and the gate allows the commit"

P1="$(co_fixture p1)"; advance_to "$P1" 8
expect_eq "1.0: the fixture starts with three entries under .bionic/tmp/" "3" "$(tmp_entries "$P1")"
P1_SUM0="$(sha_of "$P1/$PLAN_REL")"
run_close "$P1" run

expect_eq "1a: run exits 0" "0" "$CO_RC"
expect_eq "1b: act 1 — merge: reports the ancestry readback" "yes" \
  "$(contains "$CO_OUT" "merge: wave/01-fixture @ ")"
expect_eq "1c: …naming the integration branch it is reachable from" "yes" \
  "$(contains "$CO_OUT" "reachable from main @ ")"
expect_eq "1d: act 2 — worktree-removed: names the branch it deleted" "yes" \
  "$(contains "$CO_OUT" "worktree-removed: wt/01-x")"
expect_eq "1e: …and wt/01-x is actually gone" "no" "$(branch_exists "$P1" "wt/01-x")"
expect_eq "1f: act 3 — tmp-wiped: counts what it removed" "yes" \
  "$(contains "$CO_OUT" "tmp-wiped: 3 entries")"
expect_eq "1g: …and .bionic/tmp/ is empty afterwards (REQ-1: this fixture's ids read as dead, so nothing is spared — §tmp-spares below covers a live one)" "0" "$(tmp_entries "$P1")"
expect_eq "1i: act 5 — continuation: names the file it wrote" "yes" \
  "$(contains "$CO_OUT" "continuation: ")"
expect_eq "1j: …and the file is there, non-empty" "yes" \
  "$([ -s "$P1/$CONT_REL" ] && echo yes || echo no)"
expect_eq "1k: …in the 1.7.1 shape — the five headings" "yes" \
  "$(contains "$(cat "$P1/$CONT_REL")" "## Resume instruction")"
expect_eq "1l: …and it leaves the orchestrator's unknowns marked" "yes" \
  "$(contains "$(cat "$P1/$CONT_REL")" "<fill")"
expect_eq "1m: act 6 — shipped-row: prints the wave's row for the orchestrator's edit" "yes" "$(contains "$CO_OUT" "shipped-row: | 01 | ")"
HO_REL="$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$P1/$PLAN_REL" handoff 2>/dev/null | sed -n 's/^path=//p')"
expect_eq "1r2: …under the file's kind line" "bionic-handoff/v1" "$(sed -n 1p "$P1/$HO_REL" 2>/dev/null)"
expect_eq "1r3: …whose last line is the one door, naming the file" "/bionic:canonical-sdlc $HO_REL" "$(tail -1 "$P1/$HO_REL" 2>/dev/null)"
expect_eq "1r4: …and the run's log names the run's file in the handoffs folder" "yes" \
  "$([[ "$HO_REL" == .bionic/docs/record/handoffs/*-wave-01-fixture.md ]] && echo yes || echo "no: $HO_REL")"
expect_eq "1ae: run_open now reads the plan as CLOSED" "1" "$(run_open_rc "$P1/$PLAN_REL")"
expect_eq "1af: the script's own gate dry-run reported ok" "yes" "$(contains "$CO_OUT" "gate: ok")"
expect_eq "1ag: AC-4.1 — the real bash-walls.sh allows the close-out commit" "0" "$(gate_rc "$P1")"
expect_eq "1ah: act 7 — archived: passes archive_run's line through" "yes" \
  "$(contains "$CO_OUT" "archived: bionic: archive")"
expect_eq "1ai: …and the run directory stayed, the epic being open" "yes" \
  "$([ -f "$P1/$PLAN_REL" ] && echo yes || echo no)"

expect_eq "1aj: the close writes nothing into the plan: its sum is the same before and after" "$P1_SUM0" "$(sha_of "$P1/$PLAN_REL")"
P1_S8="$(co_step_answer "$P1" 8)"
expect_eq "1ak: the step answer at the close's step 8 carries what it cleaned" "n=8|done|yes|yes|state=open" \
  "$(printf '%s\n' "$P1_S8" | sed -n 1p)|$(printf '%s\n' "$P1_S8" | sed -n 's/^cleanup=//p')|$(contains "$P1_S8" "tmp-wiped=3 entries under ")|$(contains "$P1_S8" "tasks-completed=$TASKS_WORDS")|$(printf '%s\n' "$P1_S8" | tail -1)"
P1_S9="$(co_step_answer "$P1")"
expect_eq "1al: …and after the close it carries the delivery and the archive's line, the run delivered" "n=9|yes|yes|state=delivered" \
  "$(printf '%s\n' "$P1_S9" | sed -n 1p)|$(contains "$P1_S9" "delivered=")|$(contains "$P1_S9" "archived=bionic: archive")|$(printf '%s\n' "$P1_S9" | tail -1)"

PA="$(co_fixture p-arch)"; advance_to "$PA" 8; rm -f "$PA/$EPIC_REL"
run_close "$PA" run
PA_MOVED="$(find "$SANDBOX/p-arch-archive" -name "${PLAN_REL##*/}" -type f 2>/dev/null | head -1)"
expect_eq "1am: the close archives: rc 0, the plan in the archive and gone from the project" "0|yes|no" \
  "$CO_RC|$([ -n "$PA_MOVED" ] && echo yes || echo no)|$([ -f "$PA/$PLAN_REL" ] && echo yes || echo no)"
expect_eq "1an: the project's log holds the archive's field on the delivery's step, and the archive holds no record" "yes|yes|0" \
  "$(contains "$(co_step_answer "$PA" 9)" "archived=bionic: archived ")|$(contains "$(co_step_answer "$PA" 9)" "delivered=")|$(find "$SANDBOX/p-arch-archive" -type d -name record | grep -c .)"
mkdir -p "$PA/${PLAN_REL%/*}"; cp "$PA_MOVED" "$PA/$PLAN_REL"
PA_HO="$(sed -n 's/^resume point: NONE — DELIVERED at \([^;]*\);.*/\1/p' "$PA"/.bionic/docs/record/handoffs/*-wave-01-fixture.md 2>/dev/null | head -1)"
run_close "$PA" closed-form
PA_CF="$(printf '%s\n' "$CO_OUT" | sed -n 's/^resume point: NONE — DELIVERED at \([^;]*\);.*/\1/p')"
PA_HH="$(hh_report "$PA" --hand-holds | sed -n 's/^hand-holds window: .*until \([^ ]*\) (delivered:).*/\1/p')"
expect_regex "1ao: the handoff file names the delivery's instant to the second" '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$PA_HO"
expect_eq "1ap: …and closed-form and the landing report's window read that one instant" "$PA_HO|$PA_HO" \
  "$PA_CF|$(printf '%s' "$PA_HH" | sed -E 's/^([0-9-]+T[0-9]{2}:[0-9]{2})Z$/\1:00Z/')"
pa_step() { bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_step_event "$2" 9 delivered=x' _ "$REPO_ROOT/payload/scripts/lib" "$1" >/dev/null 2>&1; echo $?; }
expect_eq "1ar: the step's writer takes a run's log that is there, and refuses one that is not, making no directory" "0|2|no" \
  "$(pa_step "$PA/$LOG_REL")|$(pa_step "$SANDBOX/p-none/record/w/run.log")|$([ -d "$SANDBOX/p-none" ] && echo yes || echo no)"

PS="$(co_fixture p-again)"
printf 'run/v1|ev=step|n=8|cleanup=done|tmp-wiped=7 entries under the first close|tasks-completed=%s|at=2026-10-04T12:30:00Z\n' "$TASKS_WORDS" >> "$PS/$LOG_REL"
seal_fixture "$PS/$PLAN_REL" "$PS/$LOG_REL"
run_close "$PS" run
expect_eq "1aq: the second close delivers on the step 8 that stood, its wipe kept: one step 8 in the log" "0|yes|1|n=9" \
  "$CO_RC|$(contains "$(co_step_answer "$PS" 8)" "tmp-wiped=7 entries under the first close")|$(grep -c '|ev=step|n=8|' "$PS/$LOG_REL")|$(co_step_answer "$PS" | sed -n 1p)"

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

section "2 — AC-4.3: an unreached wt/* branch refuses by name and nothing else happens"

P2="$(co_fixture p2)"; advance_to "$P2" 8
add_unreached_branch "$P2"
PLAN_BEFORE="$(sha_of "$P2/$PLAN_REL")"
run_close "$P2" run

expect_eq "2a: the run exits 2" "2" "$CO_RC"
expect_eq "2b: …and the refusal names the branch that is not reachable" "yes" \
  "$(contains "$CO_OUT" "wt/01-y")"
expect_eq "2c: …wt/01-y survives" "yes" "$(branch_exists "$P2" "wt/01-y")"
expect_eq "2d: …and so does wt/01-x — a refusal deletes nothing at all" "yes" \
  "$(branch_exists "$P2" "wt/01-x")"
expect_eq "2e: …the tmp wipe never ran" "3" "$(tmp_entries "$P2")"
expect_eq "2f: …no continuation was written" "no" \
  "$([ -f "$P2/$CONT_REL" ] && echo yes || echo no)"
expect_eq "2g: …and the plan is byte-for-byte what it was" "$PLAN_BEFORE" \
  "$(sha_of "$P2/$PLAN_REL")"

fixture_git "$P2" branch -D wt/01-y >/dev/null 2>&1
run_close "$P2" run
expect_eq "2h: with wt/01-y gone the run exits 0" "0" "$CO_RC"
expect_eq "2i: …and the fully reachable wt/01-x is deleted" "no" "$(branch_exists "$P2" "wt/01-x")"

P2F="$(co_fixture p2f)"; advance_to "$P2F" 8
add_foreign_unreached_branch "$P2F"
run_close "$P2F" check
expect_eq "2j: check does not refuse over a foreign wt/07-z" "0" "$CO_RC"
expect_eq "2k: …and the census line names exactly the one registered tree in reach" "yes" \
  "$(contains "$CO_OUT" "worktree-removed: wt/01-x (1 registered tree)")"
expect_eq "2l: …never naming the foreign branch" "no" "$(contains "$CO_OUT" "wt/07-z")"

run_close "$P2F" run
expect_eq "2m: run does not refuse on the foreign branch either" "0" "$CO_RC"
expect_eq "2n: …wt/07-z survives — a foreign wave's tree is not this run's to judge" "yes" \
  "$(branch_exists "$P2F" "wt/07-z")"
expect_eq "2o: …while this wave's own wt/01-x is still deleted as before" "no" \
  "$(branch_exists "$P2F" "wt/01-x")"

section "4 — check is a diagnosis: it reports and changes nothing"

P4="$(co_fixture p4)"; advance_to "$P4" 8
PLAN4_SHA="$(sha_of "$P4/$PLAN_REL")"
run_close "$P4" check

expect_eq "4a: check exits 0" "0" "$CO_RC"
expect_eq "4b: …reports the merge it would attest" "yes" "$(contains "$CO_OUT" "merge:")"
expect_eq "4c: …reports the branches it would delete" "yes" \
  "$(contains "$CO_OUT" "worktree-removed:")"
expect_eq "4d: …reports what the tmp wipe would take" "yes" \
  "$(contains "$CO_OUT" "tmp-wiped: 3 entries")"
expect_eq "4f: the plan is untouched" "$PLAN4_SHA" "$(sha_of "$P4/$PLAN_REL")"
expect_eq "4h: no continuation was written" "no" \
  "$([ -f "$P4/$CONT_REL" ] && echo yes || echo no)"
expect_eq "4i: .bionic/tmp/ still holds its three entries" "3" "$(tmp_entries "$P4")"
expect_eq "4j: wt/01-x still exists" "yes" "$(branch_exists "$P4" "wt/01-x")"

section "4c — critic3 P-1 (T17): run asks the gate first; check and run agree"
P18="$(co_fixture p18)"; advance_to "$P18" 8
rm -f "$P18/.bionic/docs/record/generic-evidence.md"
PLAN18_SHA="$(sha_of "$P18/$PLAN_REL")"
run_close "$P18" check
expect_eq "4r: check on the evidence-missing plan exits 0" "0" "$CO_RC"
expect_eq "4t: …never the old sentence that promised the Step-8 block would clear it" "no" \
  "$(contains "$CO_OUT" "is what clears it")"

run_close "$P18" run
expect_eq "4v: run on the same plan refuses rc 2" "2" "$CO_RC"
expect_eq "4x: …before the first act: no merge: line was reported" "no" "$(contains "$CO_OUT" "merge: ")"
expect_eq "4y: …wt/01-x is still there" "yes" "$(branch_exists "$P18" "wt/01-x")"
expect_eq "4z: ….bionic/tmp/ still holds its three entries" "3" "$(tmp_entries "$P18")"
expect_eq "4aa: …no continuation was written" "no" \
  "$([ -f "$P18/$CONT_REL" ] && echo yes || echo no)"
expect_eq "4ac: …the plan is byte-for-byte what it was" "$PLAN18_SHA" "$(sha_of "$P18/$PLAN_REL")"

P19="$(co_fixture p19)"; advance_to "$P19" 8
run_close "$P19" run
expect_eq "4af: …and run on it exits 0" "0" "$CO_RC"
expect_eq "4ah: …and the attestation after step 8's event, as before" "yes" "$(contains "$CO_OUT" "gate: ok")"

section "4d — critic3 P-3 (T17): run refuses unless the plan reads current: 8"
for _co_cur in 7 4; do
  P20="$(co_fixture "p20-$_co_cur")"
  advance_to "$P20" "$_co_cur"
  PLAN20_SHA="$(sha_of "$P20/$PLAN_REL")"
  run_close "$P20" check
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
RELV="7.7.7-fixture"
expect_nonempty "VER0: the tool's version reads from its manifest" "$TOOLV"
expect_ne "VER0b: …and differs from the release the fixture names" "$RELV" "$TOOLV"

# epic_version_cell -> the version cell of the `| 01 |` row the last close printed, trimmed.
epic_version_cell() { printf '%s\n' "$CO_OUT" | sed -n 's/^shipped-row: | 01 | *\([^|]*[^| ]\) *|.*/\1/p' | head -1; }
delivered_line() { co_step_answer "$1" | sed -n 's/^delivered=//p'; }

PV1="$(co_fixture ver1)"; advance_to "$PV1" 8
awk -v r="$RELV" '{ print } /^walk: exempt$/ { print "release: " r }' "$PV1/$PLAN_REL" > "$PV1/plan.tmp" \
  && mv "$PV1/plan.tmp" "$PV1/$PLAN_REL"; seal_fixture "$PV1/$PLAN_REL" "$PV1/$LOG_REL"
run_close "$PV1" run
expect_eq "VER2: run with release: closes rc 0" "0" "$CO_RC"
DL1="$(delivered_line "$PV1")"
expect_nonempty "VER3: the delivered line is there to read" "$DL1"
expect_eq "VER4: …it carries the plan's release after the slug" "yes" "$(contains "$DL1" "wave-01-fixture $RELV — ")"
expect_eq "VER5: …and not the tool's version" "no" "$(contains "$DL1" "$TOOLV")"
expect_eq "VER6: the epic row's version cell is the plan's release" "$RELV" "$(epic_version_cell)"
expect_eq "VER7: the continuation header carries the release" "yes" "$(contains "$(head -1 "$PV1/$CONT_REL")" "$RELV")"
expect_eq "VER8: …and not the tool's version" "no" "$(contains "$(head -1 "$PV1/$CONT_REL")" "$TOOLV")"

PV2="$(co_fixture ver2)"; advance_to "$PV2" 8
run_close "$PV2" run
expect_eq "VER11: run with no release: closes rc 0" "0" "$CO_RC"
DL2="$(delivered_line "$PV2")"
expect_nonempty "VER12: the delivered line is there to read" "$DL2"
expect_eq "VER13: …it writes no version: the slug runs straight into the dash" "yes" "$(contains "$DL2" "wave-01-fixture — ")"
expect_eq "VER14: …and never the tool's" "no" "$(contains "$DL2" "$TOOLV")"
expect_eq "VER15: the epic row is there, with no version in its cell" "—" "$(epic_version_cell)"
expect_eq "VER16: the continuation header names the wave" "yes" "$(contains "$(head -1 "$PV2/$CONT_REL")" "wave-01-fixture")"
expect_eq "VER17: …with no version in it" "no" "$(contains "$(head -1 "$PV2/$CONT_REL")" "$TOOLV")"

section "E2E — wave-27 T4 (AC-7.1 close-out half, D14, B1): from Step 7 with no Step 9 line, the tools close the run"
PE="$(co_fixture e2e)"
E2E_SID="closeout-e2e-1"
expect_eq "E2E0: precondition: the run stands at step 7 with no step 8 or 9 event" "n=7/0" \
  "$(co_step_answer "$PE" | head -1)/$(grep -c '|ev=step|n=[89]|' "$PE/$LOG_REL")"
expect_eq "E2E0c: precondition: …and a base-sha naming a commit at or before the readings' head" "yes" \
  "$(b="$(sed -n 's/^base-sha: //p' "$PE/$PLAN_REL")"; [ -n "$b" ] && fixture_git "$PE" merge-base --is-ancestor "$b" wave/01-fixture && echo yes || echo no)"
( in_fixture "$PE" || exit 1; . "$REPO_ROOT/tests/lib/bound-marker.sh"; bound_marker "$PE" "$E2E_SID" "$PE/$PLAN_REL" ); PE_SUM="$(sha_of "$PE/$PLAN_REL")"
# The advance is stamped past any minute close-out writes (LOG_AT), as an advance and a close in one minute are.
( in_fixture "$PE" || exit 9
  HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_CLAUDE_HOME="$SB_HOME/.claude" LOG_AT=2099-01-01T00:00:59Z \
    CLAUDE_CODE_SESSION_ID="$E2E_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" current 8 ) > "$SANDBOX/e2e-poker" 2>&1
E2E_POKER_RC=$?
expect_eq "E2E1: AC-7.1 the real current 8 is admitted on the facts (exit 0)" "0" "$E2E_POKER_RC"
expect_eq "E2E3: …and the run stands at step 8, its plan unwritten" "n=8|$PE_SUM" "$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$PE/$PLAN_REL" step | head -1)|$(sha_of "$PE/$PLAN_REL")"
run_close "$PE" run
expect_eq "E2E4: AC-7.1 then close-out.sh run delivers (rc 0)" "0" "$CO_RC"
expect_eq "E2E5: …the run's step carries the delivery" "yes" "$( [ -n "$(delivered_line "$PE")" ] && echo yes || echo no)"
expect_eq "E2E6: …and reads closed, delivered at step 9 though the log's step 8 is stamped later than the close's lines" "1|n=9" \
  "$(run_open_rc "$PE/$PLAN_REL")|$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$PE/$PLAN_REL" step | head -1)"

PF="$(co_fixture e2e-fail)"; advance_to "$PF" 8
bash -c '. "$1/proof.sh" && LOG_AT=2026-10-04T13:00:00Z proof_event "$2" kind=review "head=$3" evidence=record/wave-01-fixture/structure-fail.md \
  question=structure reader=w-read result=fail scope=piece' _ "$REPO_ROOT/payload/scripts/lib" "$PF/$PLAN_REL" "$(fixture_git "$PF" rev-parse wave/01-fixture)"
run_close "$PF" check
expect_eq "E2E8: …naming the failing reading and its evidence" "yes" \
  "$(contains "$CO_OUT" "$(printf 'review\tstructure\tbionic:critic\tpiece\tfailing\trecord/wave-01-fixture/structure-fail.md')")"
PF_SHA="$(sha_of "$PF/$PLAN_REL")"
run_close "$PF" run
expect_eq "E2E9: run refuses (rc 2)" "2" "$CO_RC"
expect_eq "E2E11: …the plan untouched and wt/01-x still standing (nothing was done)" "$PF_SHA/yes" \
  "$(sha_of "$PF/$PLAN_REL")/$(branch_exists "$PF" wt/01-x)"

PR="$(co_fixture e2e-pipe)"; advance_to "$PR" 8
sed 's/^archive-root: /release: 1.2|3\narchive-root: /' "$PR/$PLAN_REL" > "$PR/$PLAN_REL.n" && mv "$PR/$PLAN_REL.n" "$PR/$PLAN_REL"
seal_fixture "$PR/$PLAN_REL" "$PR/$LOG_REL"
PR_SHA="$(sha_of "$PR/$PLAN_REL")"
run_close "$PR" run
expect_eq "E2E14: A-orch-28 run refuses a release holding a | (rc 2)" "2" "$CO_RC"
expect_eq "E2E16: …the plan untouched and wt/01-x still standing" "$PR_SHA/yes" "$(sha_of "$PR/$PLAN_REL")/$(branch_exists "$PR" wt/01-x)"
co_hold_state() {  # <project> -> open|closed, the state of the run's latest hold:merge round; nothing when none
  bash -c '. "$1/run.sh" && . "$1/owed.sh" && owed_rounds hold:merge "$2" "$3"' _ "$REPO_ROOT/payload/scripts/lib" "$1/$PLAN_REL" "$1" 2>/dev/null \
    | tail -1 | cut -f3
}
expect_eq "E2E17: the refused close holds the merge on the run's register" "open" "$(co_hold_state "$PR")"
sed 's/^release: 1\.2|3$/release: 1.2.3/' "$PR/$PLAN_REL" > "$PR/$PLAN_REL.n" && mv "$PR/$PLAN_REL.n" "$PR/$PLAN_REL"
seal_fixture "$PR/$PLAN_REL" "$PR/$LOG_REL"
run_close "$PR" run
expect_eq "E2E18: …and the close that delivers releases it" "0|closed" "$CO_RC|$(co_hold_state "$PR")"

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
expect_contains "BH1 …so the close refuses it, naming integration-branch: in the plan's header" "integration-branch: <branch>' to the plan's header" "$BA_REF"
expect_absent "BH1b …and no state section" "SDLC State" "$BA_REF"
PBW="$(co_fixture branch-agree-wb)"; /usr/bin/grep -v '^working-branch:' "$PBW/$PLAN_REL" > "$PBW/$PLAN_REL.b" && mv "$PBW/$PLAN_REL.b" "$PBW/$PLAN_REL"
run_close "$PBW" check; BA_REF="$(printf '%s\n' "$CO_OUT" | /usr/bin/grep 'close-out refused')"
expect_contains "BH2 a page whose header names no working-branch: refused, naming the header as its place" "working-branch: <branch>' to the plan's header" "$BA_REF"
expect_absent "BH2b …and no state section" "SDLC State" "$BA_REF"
ba_card() {  # <project> -> the integration branch card.sh step0 prints for the plan, a ## Goal added first
  awk '/^## (SDLC State|Tasks)/ && !g { print "## Goal"; print ""; print "A fixture goal."; print ""; g = 1 } { print }' "$1/$PLAN_REL" \
    > "$1/$PLAN_REL.g" && mv "$1/$PLAN_REL.g" "$1/$PLAN_REL"
  bash "$REPO_ROOT/payload/scripts/card.sh" step0 "$1/$PLAN_REL" 2>/dev/null | sed -n 's/^    integration  *\([^ ]*\) .*/\1/p'
}

PBF="$(co_fixture branch-agree-fm)"   # a page at 15 names its branch in its header alone
ba_doors "$PBF"
expect_eq "BA2b check and closed-form both name the header's branch (check prints its merge verdict only past its refusal)" \
  "main|main" "$BA_CHECK|$BA_CLOSED"
expect_eq "BA4 the card reads the header's branch too" "main" "$(ba_card "$PBF")"
# fails-when: the check is not asked of a page at 15, or asks some reader other than the plan's and the epic's headers.
ba_gate() {  # <project> <epic's branch> -> <plan version>|<gate audit lines for the plan, yes or no>|<merge-target finding>
  local e="$1/.bionic/docs/plans/epic-fx/epic.plan.md" a
  awk -v b="$2" 'NR == 1 && $0 == "---" { print; print "integration-branch: " b; next }
    /^canonical_sdlc_version: / { print "canonical_sdlc_version: 15"; next }
    /^## / { s = ($0 == "## SDLC State") } !s' "$e" > "$e.b" && mv "$e.b" "$e"
  awk 'NR == 1 && $0 == "---" { print; print "epic: epic-fx"; next } { print }' "$1/$PLAN_REL" > "$1/$PLAN_REL.e" \
    && mv "$1/$PLAN_REL.e" "$1/$PLAN_REL"
  advance_to "$1" 8; gate_rc "$1" >/dev/null
  a="$(cat "$SB_HOME"/.claude/logs/*/sdlc-audit.md 2>/dev/null | grep -F "($1/$PLAN_REL)")"
  printf '%s|%s|%s\n' "$(sed -n 's/^canonical_sdlc_version: //p' "$1/$PLAN_REL")" \
    "$(printf '%s\n' "$a" | grep -q 'evidence-gate ' && echo yes || echo no)" \
    "$(printf '%s\n' "$a" | sed -n "s/.* merge-target: \(plan integration-branch .*\) (.*/\1/p" | tail -1)"
}
expect_eq "BA6 a plan at 15 and its epic naming one branch: the gate reads them at Step 8 and logs no merge-target finding" \
  "15|yes|" "$(ba_gate "$(co_fixture branch-agree-gate)" main)"
expect_eq "BA7 …naming two, it logs the finding with both" \
  "15|yes|plan integration-branch 'main' != epic 'epic-fx' integration-branch 'trunk'" "$(ba_gate "$(co_fixture branch-differ-gate)" trunk)"
BAT="$SANDBOX/ba-tree"; mkdir -p "$BAT/payload"; cp -R "$BIONIC_HOOKS_DIR" "$BAT/hooks"; cp -R "$REPO_ROOT/payload/scripts" "$BAT/payload/scripts"
printf '%s\n' 'v="$(plan_frontmatter_get "$p" integration-branch)"' > "$BAT/hooks/planted.sh"
expect_eq "BA5 the grep finds the planted reader and lib/plan.sh's, nothing else" "hooks/planted.sh:1 payload/scripts/lib/plan.sh:2" \
  "$( (cd "$BAT" && /usr/bin/grep -rn 'integration-branch' hooks payload) | /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#|(die|usage|_co_refuse|log_finding)( [a-z-]+)? "' \
     | cut -d: -f1 | uniq -c | awk '{ print $2 ":" $1 }' | LC_ALL=C sort | paste -sd' ' -)"

section "DEPLOY — a run that names a deploy target is delivered only with what was deployed, verified and monitored"
dp_fixture() {  # <name> <deploy target> -> a fixture at step 8 whose plan names that target
  local p; p="$(co_fixture "$1")"; advance_to "$p" 8
  sed "s|^deploy_target: n/a\$|deploy_target: $2|" "$p/$PLAN_REL" > "$p/$PLAN_REL.d" && mv "$p/$PLAN_REL.d" "$p/$PLAN_REL"
  seal_fixture "$p/$PLAN_REL" "$p/$LOG_REL"
  printf '%s\n' "$p"
}
dp_close() {  # <project> <verb> [<option> <value>]... -> CO_OUT and CO_RC, as run_close with the options after the verb
  local proj="$1" verb="$2" f="$SANDBOX/co-out"; shift 2
  ( in_fixture "$proj" || exit 9
    HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO_ROOT/payload" BIONIC_CLAUDE_HOME="$SB_HOME/.claude" \
      bash "$SCRIPT" "$proj/$PLAN_REL" "$verb" "$@" ) > "$f" 2>&1
  CO_RC=$?; CO_OUT="$(cat "$f")"; rm -f "$f"
}
dp_events() { awk -F'|' '{ print $2 }' "$1/$LOG_REL" | LC_ALL=C sort -u | paste -sd' ' -; }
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
  "$(grep -c '|ev=step|n=9|' "$PDN/$LOG_REL")|$(grep '|ev=step|n=9|' "$PDN/$LOG_REL" | grep -c '|deployed=build 7 to vercel production|verified=the smoke walk passed on the live URL|monitored=uptime pages on a 5xx|')"
PDO="$(co_fixture dp-off)"; advance_to "$PDO" 8
dp_close "$PDO" run --deployed "build 7"
expect_eq "DP7: a run naming no target is refused the words, with nothing done" "2|yes|yes|n=8" \
  "$CO_RC|$(contains "$CO_OUT" "names no deploy target")|$(branch_exists "$PDO" wt/01-x)|$(co_step_answer "$PDO" | sed -n 1p)"
dp_close "$PDO" check
DP_CK="$CO_OUT"
run_close "$PDO" run
expect_eq "DP8: …given none, check owes none and run closes as before, no deploy on its step" "yes|0|yes|no" \
  "$(contains "$DP_CK" "deploy: none owed")|$CO_RC|$(contains "$(co_step_answer "$PDO")" "delivered=")|$(contains "$(co_step_answer "$PDO")" "deployed=")"
expect_eq "DP9: the deploy writes no new event type: both closes leave the same set" "$(dp_events "$PDO")" "$(dp_events "$PDN")"
expect_nonempty "DP9b: …and the set is read" "$(dp_events "$PDN")"

section "SEAL — close-out drops the run's copy of its log after the delivery is logged and before the archive moves the plan"
# The order is read from a copy of the scripts with two spies that call the real functions on.
seal_count() { ls "$1"/.git/bionic-seal/*.copy 2>/dev/null | wc -l | tr -d ' '; }
SPY_DIR="$SANDBOX/scripts-spy"; SPY_LOG="$SANDBOX/seal-spy.log"
rm -rf "$SPY_DIR"; cp -R "$REPO_ROOT/payload/scripts" "$SPY_DIR"
cat >> "$SPY_DIR/lib/log.sh" <<'SPY'
eval "_spy_$(declare -f log_copy_drop)"
log_copy_drop() {
  printf 'remove: delivered-lines=%s\n' "$(grep -c '|ev=step|n=9|.*delivered=' "$SPY_LOGFILE" 2>/dev/null)" >> "$SPY_LOG"
  if [ -n "${SPY_HOLD:-}" ] && log_copy_of "$1"; then mkdir -p "${LOG_COPY_REC%/*}/.reap"; printf '%s\n' "$SPY_HOLD" > "${LOG_COPY_REC%/*}/.reap/pid"; fi
  _spy_log_copy_drop "$@"
}
SPY
cat >> "$SPY_DIR/lib/archive.sh" <<'SPY'
eval "_spy_$(declare -f archive_run)"
archive_run() {
  printf 'archive: seals=%s plan-present=%s\n' "$(ls "$(git -C "$1" rev-parse --absolute-git-dir)"/bionic-seal/*.copy 2>/dev/null | wc -l | tr -d ' ')" \
    "$(ls "$1"/*.plan.md 2>/dev/null | wc -l | tr -d ' ')" >> "$SPY_LOG"
  _spy_archive_run "$@"
}
SPY
SCRIPT_REAL="$SCRIPT"

PS1="$(co_fixture seal-arch)"; advance_to "$PS1" 8; rm -f "$PS1/$EPIC_REL"
expect_eq "SEAL0: precondition: the fixture's run has a copy of its log, one in its repository's common git directory" "1" "$(seal_count "$PS1")"
approved_of() { bash -c '. "$1/seal.sh" && _seal_place "$2" && printf "%s" "${_SEAL_FILE%.seal}.approved"' _ "$REPO_ROOT/payload/scripts/lib" "$1"; }
SEAL_APP="$(approved_of "$PS1/$PLAN_REL")"; cp "$PS1/$PLAN_REL" "$SEAL_APP"
expect_true "SEAL0b: precondition: the plan's approved text stands in the home" test -f "$SEAL_APP"
rm -f "$SPY_LOG"; export SPY_LOG SPY_LOGFILE="$PS1/$LOG_REL"; SCRIPT="$SPY_DIR/close-out.sh"
run_close "$PS1" run
SCRIPT="$SCRIPT_REAL"; unset SPY_LOGFILE
expect_eq "SEAL1: the close that archives exits 0, the plan gone from the project and in the archive" "0|no|yes" \
  "$CO_RC|$([ -f "$PS1/$PLAN_REL" ] && echo yes || echo no)|$([ -n "$(find "$SANDBOX/seal-arch-archive" -name "${PLAN_REL##*/}" -type f 2>/dev/null | head -1)" ] && echo yes || echo no)"
expect_eq "SEAL2: …and no copy, nor the plan's approved text, stands for the run afterwards" "0|no" \
  "$(seal_count "$PS1")|$([ -e "$SEAL_APP" ] && echo yes || echo no)"
expect_eq "SEAL3: the copy was dropped once, with the delivery already in the log" "remove: delivered-lines=1" "$(grep '^remove:' "$SPY_LOG" 2>/dev/null)"
expect_eq "SEAL4: …and no copy stood when the archive was entered, the plan still in place" "archive: seals=0 plan-present=1" "$(grep '^archive:' "$SPY_LOG" 2>/dev/null)"
expect_eq "SEAL4b: …the copy's drop before the archive's entry, in the order the spies wrote them" "remove|archive" \
  "$(sed -n 's/^\([a-z]*\):.*/\1/p' "$SPY_LOG" | paste -sd'|' -)"

PS2="$(co_fixture seal-stay)"; advance_to "$PS2" 8
expect_eq "SEAL5: precondition: a copy stands" "1" "$(seal_count "$PS2")"
run_close "$PS2" run
expect_eq "SEAL6: a close whose plan stays in an open epic drops the copy too, the plan in place" "0|0|yes" \
  "$CO_RC|$(seal_count "$PS2")|$([ -f "$PS2/$PLAN_REL" ] && echo yes || echo no)"

# The spy takes the lock as the drop begins: held from the start, it would turn the close away at its gate.
PS3="$(co_fixture seal-held)"; advance_to "$PS3" 8; rm -f "$PS3/$EPIC_REL"
expect_eq "SEAL7: precondition: the run's copy stands, and no lock is held before the close" "1|no" \
  "$(seal_count "$PS3")|$([ -d "$PS3/.git/bionic-seal/.reap" ] && echo yes || echo no)"
export SPY_LOG SPY_LOGFILE="$PS3/$LOG_REL" SPY_HOLD="$$"; SCRIPT="$SPY_DIR/close-out.sh"
run_close "$PS3" run
SCRIPT="$SCRIPT_REAL"; unset SPY_LOGFILE SPY_HOLD
expect_eq "SEAL8: the lock not had refuses the close (rc 2), naming the copy" "2|yes" \
  "$CO_RC|$(contains "$CO_OUT" "the run's copy of its log could not be dropped")"
expect_eq "SEAL9: …the copy still stands and the plan was not moved" "1|yes" "$(seal_count "$PS3")|$([ -f "$PS3/$PLAN_REL" ] && echo yes || echo no)"
sh -c 'exit 0' & SEAL_DEAD=$!; wait "$SEAL_DEAD"
PS4="$(co_fixture seal-dead)"; advance_to "$PS4" 8; rm -f "$PS4/$EPIC_REL"
mkdir "$PS4/.git/bionic-seal/.reap"; printf '%s\n' "$SEAL_DEAD" > "$PS4/.git/bionic-seal/.reap/pid"
run_close "$PS4" run
expect_eq "SEAL10: the same close under a dead holder's lock takes it over, drops the copy and archives" "0|0|no" \
  "$CO_RC|$(seal_count "$PS4")|$([ -f "$PS4/$PLAN_REL" ] && echo yes || echo no)"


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
  expect_eq "SEAL13-$BS_ROAD: and the card's last line says the binding record was dropped" "yes" \
    "$(printf '%s\n' "$CO_OUT" | tail -1 | /usr/bin/grep -q '^disengaged: .*binding record' && echo yes || echo no)"
done


section "INSTRUCTED — REQ-6 AC-6.3: the close refuses to deliver while a standing instruction has no disposal"
# fails-when: the close's pre-flight skips the instruction reader, so the run is delivered with I1 standing; a disposal
# is not read; a disposal to the person's file is written on words they never typed.
PI="$(mk_fixture p-instructed)"; advance_to "$PI" 8
printf 'run/v1|ev=instruct|act=given|id=I1|said=push as the named account only|at=2026-10-04T12:10:00Z\nrun/v1|ev=instruct|act=given|id=I2|said=keep each reply under ten lines|at=2026-10-04T12:11:00Z\n' >> "$PI/$LOG_REL"
seal_fixture "$PI/$PLAN_REL" "$PI/$LOG_REL"
PI_SID="c105e0a1-0000-4000-8000-0000000000c6"
( in_fixture "$PI" || exit 1; . "$CO_HERE/lib/bound-marker.sh" || exit 1; bound_marker "$PI" "$PI_SID" "$PI/$PLAN_REL" ) >/dev/null 2>&1
PI_TX="$SB_HOME/.claude/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$REPO_ROOT/payload/scripts/lib" "$PI")/$PI_SID.jsonl"
mkdir -p "${PI_TX%/*}"; cat "$REPO_ROOT/tests/fixtures/transcript-move/frame.jsonl" > "$PI_TX"
jq -c '.message.content = "put the reply rule in my own file"' "$REPO_ROOT/tests/fixtures/transcript-move/typed.jsonl" >> "$PI_TX"
printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "$REPO_ROOT" "$PI" > "$PI/.bionic/tmp/loaded-$PI_SID.state"
pi_poke() { PI_OUT="$(cd "$PI" && HOME="$SB_HOME" CLAUDE_CONFIG_DIR="$SB_HOME/.claude" CLAUDE_CODE_SESSION_ID="$PI_SID" CLAUDE_PROJECT_DIR= \
  bash "$REPO_ROOT/hooks/session-poker.sh" instruct "$@" 2>&1)"; PI_RC=$?; }
pi_delivered() { /usr/bin/grep -q '|ev=step|n=9|.*delivered=' "$PI/$LOG_REL" && echo yes || echo no; }
run_close "$PI" run
expect_eq "IX-1 with I1 and I2 given and not disposed, the close is held (exit non-zero), naming each, and nothing is delivered" "yes|yes|yes|no" \
  "$([ "$CO_RC" -ne 0 ] && echo yes || echo no)|$(contains "$CO_OUT" "I1")|$(contains "$CO_OUT" "I2")|$(pi_delivered)"
pi_poke dispose I1 requirement REQ-6
expect_eq "IX-2 instruct dispose I1 requirement REQ-6 exits 0, one disposal in the run's log" "0|1" \
  "$PI_RC|$(/usr/bin/grep -c '|ev=instruct|act=disposed|id=I1|to=requirement|ref=REQ-6|' "$PI/$LOG_REL")"
pi_poke dispose I2 file 'words never typed here'
expect_eq "IX-3 a disposal to the person's file on words never typed is refused (exit 1), writing no disposal" "1|0" \
  "$PI_RC|$(/usr/bin/grep -c '|ev=instruct|act=disposed|id=I2|' "$PI/$LOG_REL")"
run_close "$PI" run
expect_eq "IX-4 …so the close is still held, naming I2 and no longer I1" "yes|yes|no|no" \
  "$([ "$CO_RC" -ne 0 ] && echo yes || echo no)|$(contains "$CO_OUT" "I2 ")|$(contains "$CO_OUT" "I1 ")|$(pi_delivered)"
pi_poke dispose I2 file 'put the reply rule in my own file'
expect_eq "IX-5 on the words the person typed, the disposal to their file is written (exit 0)" "0|1" \
  "$PI_RC|$(/usr/bin/grep -c '|ev=instruct|act=disposed|id=I2|to=file|said=put the reply rule in my own file|' "$PI/$LOG_REL")"
run_close "$PI" run
expect_eq "IX-6 every instruction disposed, the close delivers (exit 0)" "0|yes" "$CO_RC|$(pi_delivered)"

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
