#!/bin/bash
# tests/close-out-2.test.sh — payload/scripts/close-out.sh, part 2: 4f, §5, §SCRATCH, LANDINGS, CLOSED. Helpers: tests/close-out.prelude.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/roster-row.sh"   # the one roster-row builder
. "$(dirname "$0")/close-out.prelude.sh"

section "4f — REQ-1 (AC-1.1–1.4): the close prints the epic's row and writes no epic plan; the ADR cell is read, not marked"
# The helpers read the fixture with their own awk: a planned table above or beside the shipped one is the trap.

printed_row() { printf '%s\n' "$CO_OUT" | sed -n 's/^shipped-row: //p'; }
printed_adr_cell() { printed_row | awk -F'|' '{ c = $6; gsub(/^[ \t]+|[ \t]+$/, "", c); print c }'; }

# epic_planned_first -> an epic whose planned table, above the shipped one, holds this wave's `| 01 |` row.
epic_planned_first() {
  cat <<'EPIC78'
---
canonical_sdlc_version: 15
---

# epic-fx

## Waves — planned

| wave | version | slug | brief | status |
|---|---|---|---|---|
| 01 | 0.0.2 | fixture | a planned wave | planned |
| 09 | 0.0.9 | other | another | planned |

## Waves — shipped

| wave | version | plan | spec / requirements | ADRs | shipped |
|---|---|---|---|---|---|
| 00 | 0.0.1 | `wave-00-seed.plan.md` | — | — | 2026-01-01 |
EPIC78
}

# row_whole <project> -> yes when the last close printed the row whole, the close's date read apart.
row_whole() {
  case "$(printed_row)" in '| 01 | — | `wave-01-fixture.plan.md` | `wave-01-fixture.spec.md`, `.requirements.md` | — | '*", main @ $(fixture_git "$1" rev-parse --short main) |") echo yes ;; *) echo no ;; esac
}

T78="$(co_fixture t78a)"; advance_to "$T78" 8
epic_planned_first > "$T78/$EPIC_REL"
EPIC_SUM78="$(sha_of "$T78/$EPIC_REL")"
expect_eq "78.0: the extractor reads both tables: wave 00 is one shipped row and no planned one, wave 01 one planned row and no shipped one" "1/0/1/0" \
  "$(rows_with_wave "$T78/$EPIC_REL" shipped 00)/$(rows_with_wave "$T78/$EPIC_REL" planned 00)/$(rows_with_wave "$T78/$EPIC_REL" planned 01)/$(rows_with_wave "$T78/$EPIC_REL" shipped 01)"
run_close "$T78" check
expect_eq "78.1a: check prints the row, and does not call wave 01 already listed" "yes/no" \
  "$(contains "$CO_OUT" "shipped-row: | 01 | ")/$(contains "$CO_OUT" "already listed")"
run_close "$T78" run
expect_eq "78.1d: run exits 0, the epic plan's checksum is what it was, and the shipped table holds no wave-01 row" "0/$EPIC_SUM78/0" \
  "$CO_RC/$(sha_of "$T78/$EPIC_REL")/$(rows_with_wave "$T78/$EPIC_REL" shipped 01)"
expect_eq "78.1e: …the output holds the row whole, once, and one line saying the edit is the orchestrator's" "yes/1/1" \
  "$(row_whole "$T78")/$(printed_row | wc -l | tr -d ' ')/$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -c '^epic-edit: .*writes no plan')"
run_close "$T78" run
expect_eq "78.2e: a second run prints no second row and leaves the epic plan as it was" "0/$EPIC_SUM78" "$(printed_row | wc -l | tr -d ' ')/$(sha_of "$T78/$EPIC_REL")"

# fails-when: the epic row names the local main, which the remote's merge has moved past.
T89R="$(co_fixture t89r)"; advance_to "$T89R" 8
git init -q --bare "$SANDBOX/t89r-remote.git" && fixture_git "$T89R" remote add origin "$SANDBOX/t89r-remote.git" \
  && fixture_git "$T89R" push -q origin main wave/01-fixture >/dev/null 2>&1 \
  && git clone -q -b main "$SANDBOX/t89r-remote.git" "$SANDBOX/t89r-clone" >/dev/null 2>&1 \
  && printf 'merged at the remote\n' >> "$SANDBOX/t89r-clone/file.txt" && fixture_git "$SANDBOX/t89r-clone" commit -q -am "remote merge" \
  && fixture_git "$SANDBOX/t89r-clone" push -q origin main >/dev/null 2>&1 || maker_stop t89r "the remote fixture was not made"
T89R_LOCAL="$(fixture_git "$T89R" rev-parse --short main)"; T89R_REMOTE="$(fixture_git "$SANDBOX/t89r-clone" rev-parse --short HEAD)"
run_close "$T89R" run
expect_eq "89.1: with local main one commit behind the remote's merge, the epic row names the remote's commit, not the local one" "0|yes|no" \
  "$CO_RC|$(contains "$(printed_row)" ", main @ $T89R_REMOTE |")|$(contains "$(printed_row)" "@ $T89R_LOCAL |")"

T78C="$(co_fixture t78c)"; advance_to "$T78C" 8
epic_planned_first | awk '/^## Waves — shipped/ { exit } { print }' > "$T78C/$EPIC_REL"
EPIC_C_SHA="$(sha_of "$T78C/$EPIC_REL")"
run_close "$T78C" run
expect_eq "78.3b: run closes rc 0, the plan reads closed, and the epic plan is what it was" "0|1|$EPIC_C_SHA" \
  "$CO_RC|$(run_open_rc "$T78C/$PLAN_REL")|$(sha_of "$T78C/$EPIC_REL")"
expect_eq "78.3e: …the output holds the row, and the header of the table to add it to" "yes/yes" \
  "$(row_whole "$T78C")/$(contains "$CO_OUT" "| wave | version | plan | spec / requirements | ADRs | shipped |")"

T78D="$(co_fixture t78d)"; advance_to "$T78D" 8
awk '$0 == "canonical_sdlc_version: 14" { $0 = "canonical_sdlc_version: 15" } /^## / { s = ($0 == "## SDLC State") } !s' \
  "$T78D/$EPIC_REL" > "$T78D/epic.15" && mv "$T78D/epic.15" "$T78D/$EPIC_REL"
mkdir -p "$T78D/.bionic/docs/record/epic-fx"; printf 'run/v1|ev=step|n=4|at=2026-10-04T00:04:00Z\n' > "$T78D/.bionic/docs/record/epic-fx/run.log"
EPIC_SUM78D="$(sha_of "$T78D/$EPIC_REL")"
run_close "$T78D" run
expect_eq "78.4a: the close under an epic at 15 exits 0, prints the wave's row once, leaves the epic plan as it was, and the epic's page reads 15" "0|1|$EPIC_SUM78D|15" \
  "$CO_RC|$(printed_row | wc -l | tr -d ' ')|$(sha_of "$T78D/$EPIC_REL")|$(sed -n 's/^canonical_sdlc_version: //p' "$T78D/$EPIC_REL")"
EPIC_STEP="$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$T78D/$EPIC_REL" step 2>&1)"
expect_eq "78.4b: …and the reader reads the epic open at the step it held" "yes|yes" "$(contains "$EPIC_STEP" "n=4")|$(contains "$EPIC_STEP" "state=open")"

# mk_spec <project> <adrs-line|-> -> writes the spec the plan names.
mk_spec() {
  mkdir -p "$1/.bionic/docs/specs/epic-fx"
  {
    printf -- '---\nsdlc-step: 2\n'
    [ "$2" = "-" ] || printf '%s\n' "$2"
    printf -- '---\n\n# fixture spec\n'
  } > "$1/.bionic/docs/specs/epic-fx/wave-01-fixture.spec.md"
}
SPEC_KEY="spec: specs/epic-fx/wave-01-fixture.spec.md"

T86="$(co_fixture t86a)"; advance_to "$T86" 8
set_plan_keys "$T86" "$SPEC_KEY" "-"
mk_spec "$T86" "adrs: adrs/epic-fx/adr-040-first-thing.md · adrs/epic-fx/adr-041-second-thing.md"
run_close "$T86" run
expect_eq "86.0: run exits 0" "0" "$CO_RC"
expect_eq "86.1: the ADRs cell reads the spec's two ADRs, numbers joined by a comma" "040, 041" "$(printed_adr_cell)"

T86B="$(co_fixture t86b)"; advance_to "$T86B" 8
set_plan_keys "$T86B" "$SPEC_KEY" "-"
mk_spec "$T86B" "-"
/usr/bin/grep -v '^adrs:' "$T86B/$PLAN_REL" > "$T86B/plan.tmp" && mv "$T86B/plan.tmp" "$T86B/$PLAN_REL"
PRE_86B="$(presence_state "$T86B")/$(sha_of "$T86B/$PLAN_REL")/$(sha_of "$T86B/$EPIC_REL")"
run_close "$T86B" run
expect_eq "86.2a: a wave with no adrs: in spec or plan is refused (rc 2), naming the field" "2/yes" \
  "$CO_RC/$(contains "$CO_OUT" "adrs:")"
expect_eq "86.2b: …no placeholder was written: the epic table carries no wave 01 row, and nothing else changed" "0/yes" \
  "$(printed_row | wc -l | tr -d ' ')/$([ "$PRE_86B" = "$(presence_state "$T86B")/$(sha_of "$T86B/$PLAN_REL")/$(sha_of "$T86B/$EPIC_REL")" ] && echo yes || echo no)"

T86C="$(co_fixture t86c)"; advance_to "$T86C" 8
set_plan_keys "$T86C" "$SPEC_KEY" "adrs: adrs/epic-fx/adr-039-from-the-plan.md"
mk_spec "$T86C" "-"
run_close "$T86C" run
expect_eq "86.3: a spec without adrs: falls back to the plan's adrs:" "039" "$(printed_adr_cell)"

T86D="$(co_fixture t86d)"; advance_to "$T86D" 8
set_plan_keys "$T86D" "-" "adrs: adrs/epic-fx/adr-038-from-the-plan.md"
run_close "$T86D" run
expect_eq "86.4: a plan whose spec file is not on disk falls back to the plan's adrs:" "038" "$(printed_adr_cell)"

section "5 — REQ-1 (AC-1.1–1.3): a close-out spares a live neighbour's session state, its load record among it, and its typed words are still taken"
# "Live" is a real backgrounded process named in a session file under the sandboxed HOME, as session-sweep proves it.
# fails-when: the load record is in no owned class, so the wipe removes B's and counts it nowhere.

TS_SID_A="closeout-suite-session-a1a1a1a1"
TS_SID_B="closeout-suite-session-b2b2b2b2"


P5="$(co_fixture p5)"; advance_to "$P5" 8
for s in "$TS_SID_A" "$TS_SID_B"; do
  plant_tmp_session "$P5" "$s"
  printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "$REPO_ROOT/payload" "$P5" > "$P5/.bionic/tmp/loaded-$s.state"
done

sleep 3600 &
TS_B_PID=$!
TS_LIVE_PIDS="${TS_LIVE_PIDS} $(own_pid "$TS_B_PID")"
mkdir -p "$SB_HOME/.claude/sessions"
jq -nc --arg sid "$TS_SID_B" --argjson pid "$TS_B_PID" --arg cwd "$P5" \
  '{sessionId:$sid,pid:$pid,cwd:$cwd}' > "$SB_HOME/.claude/sessions/${TS_SID_B}.json"
TS_B_T="$SB_HOME/.claude/projects/$(cd "$P5" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')/$TS_SID_B.jsonl"; mkdir -p "${TS_B_T%/*}"
jq -c '.message.content = "keep the neighbour running please"' "$REPO_ROOT/tests/fixtures/transcript-move/typed.jsonl" > "$TS_B_T"
ts_b_said() {  # <words> -> user_said status and SAID_SESSION, as B
  ( cd "$P5" && CLAUDE_CONFIG_DIR="$SB_HOME/.claude" CLAUDE_CODE_SESSION_ID="$TS_SID_B" \
      bash -c '. "$1/said.sh" || exit 9; user_said "$2"; printf "%s|%s" "$?" "$SAID_SESSION"' _ "$REPO_ROOT/payload/scripts/lib" "$1" )
}

expect_eq "5.0: the fixture starts with 15 entries under .bionic/tmp/ (3 baseline + 6 A + 6 B)" \
  "15" "$(tmp_entries "$P5")"
expect_eq "NB-0 precondition: before the close, B's typed words are taken from B's transcript" "0|$TS_SID_B" "$(ts_b_said 'keep the neighbour running')"

run_close_as "$TS_SID_A" "$P5" run
expect_eq "5.1: run (as A, with B live) exits 0" "0" "$CO_RC"

for c in engaged roster patrol preflight sweeper; do
  expect_eq "5.2 ($c): B's $c-keyed file survives A's close-out" "yes" \
    "$(tmp_file_exists "$P5" "$c" "$TS_SID_B")"
done
for c in engaged roster patrol preflight sweeper; do
  expect_eq "5.3 ($c): A's own $c-keyed file is removed" "no" \
    "$(tmp_file_exists "$P5" "$c" "$TS_SID_A")"
done
expect_eq "NB-2 B's load record survives A's close-out, and A's own is removed" "yes|no" \
  "$(tmp_file_exists "$P5" loaded "$TS_SID_B")|$(tmp_file_exists "$P5" loaded "$TS_SID_A")"
expect_eq "NB-3 after it, B's typed words are still taken" "0|$TS_SID_B" "$(ts_b_said 'keep the neighbour running')"
expect_eq "5.4: only B's 6 spared files remain under .bionic/tmp/" "6" "$(tmp_entries "$P5")"
expect_eq "5.5: tmp-wiped: names the total scanned" "yes" \
  "$(contains "$CO_OUT" "tmp-wiped: 15 entries under")"
expect_contains "NB-4 the tmp-wiped line counts B's load record among the spared, beside its five state files" \
  "6 spared for a live neighbour session" "$(printf '%s\n' "$CO_OUT" | /usr/bin/grep '^tmp-wiped: ')"


TS_SID_D="closeout-suite-session-d4d4d4d4"
P6="$(co_fixture p6)"; advance_to "$P6" 8
plant_tmp_session "$P6" "$TS_SID_A"
plant_tmp_session "$P6" "$TS_SID_D"
# TS_SID_D is never registered, so it reads dead.

run_close_as "$TS_SID_A" "$P6" run
expect_eq "5.7: run (as A, with D dead) exits 0" "0" "$CO_RC"
for c in engaged roster patrol preflight sweeper; do
  expect_eq "5.8 ($c): D's dead $c-keyed file is removed, not spared" "no" \
    "$(tmp_file_exists "$P6" "$c" "$TS_SID_D")"
done
expect_eq "5.9: .bionic/tmp/ is empty afterwards — nothing here is live" "0" "$(tmp_entries "$P6")"


P7="$(co_fixture p7)"; advance_to "$P7" 8
for c in workspaces gate; do
  for s in "$TS_SID_A" "$TS_SID_B" "$TS_SID_D"; do
    printf '%s state for %s\n' "$c" "$s" > "$P7/.bionic/tmp/$c-$s.state"
  done
done
run_close_as "$TS_SID_A" "$P7" run
expect_eq "5.10: run (as A, with B live and D dead, workspaces and gate files only) exits 0" "0" "$CO_RC"
for c in workspaces gate; do
  expect_eq "5.11 ($c): live B's $c file survives A's close-out" "yes" \
    "$(tmp_file_exists "$P7" "$c" "$TS_SID_B")"
  expect_eq "5.12 ($c): A's own $c file is removed" "no" \
    "$(tmp_file_exists "$P7" "$c" "$TS_SID_A")"
  expect_eq "5.13 ($c): dead D's $c file is removed" "no" \
    "$(tmp_file_exists "$P7" "$c" "$TS_SID_D")"
done
expect_eq "5.14: only B's 2 spared files remain under .bionic/tmp/" "2" "$(tmp_entries "$P7")"

section "§SCRATCH — REQ-8 (AC-8.4): the wipe removes nothing a live agent owns under the scratch root"
# The scratch folders are keyed by no state class; C is live as §5's B, D unregistered and dead.
# fails-when: after the wipe, a file under a live session's scratch folder, or under a live agent of A's, is gone.
TS_SID_C="closeout-suite-session-c3c3c3c3"
P8="$(co_fixture p8)"; advance_to "$P8" 8
for sc in "$TS_SID_C/w-c/keep.txt" "$TS_SID_A/w-live/notes.txt" "$TS_SID_A/w-gone/old.txt" "$TS_SID_D/w-d/old.txt"; do
  mkdir -p "$P8/.bionic/tmp/scratch/${sc%/*}" && printf 'scratch of %s\n' "$sc" > "$P8/.bionic/tmp/scratch/$sc"
done
roster_row_fixture session="$TS_SID_A" name=w-live agent_id=alive-1111 \
  launched_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$P8/.bionic/tmp/roster-$TS_SID_A.state"
sleep 3600 &
TS_C_PID=$!
TS_LIVE_PIDS="${TS_LIVE_PIDS} $(own_pid "$TS_C_PID")"
jq -nc --arg sid "$TS_SID_C" --argjson pid "$TS_C_PID" --arg cwd "$P8" \
  '{sessionId:$sid,pid:$pid,cwd:$cwd}' > "$SB_HOME/.claude/sessions/${TS_SID_C}.json"
expect_eq "SC-0 precondition: the four planted scratch files stand, and w-live reads open on A's roster" "4|w-live" \
  "$(find "$P8/.bionic/tmp/scratch" -type f | wc -l | tr -d ' ')|$(bash -c '. "$1/roster.sh" && roster_open_names "$2"' _ "$REPO_ROOT/payload/scripts/lib" "$P8/.bionic/tmp/roster-$TS_SID_A.state")"
run_close_as "$TS_SID_A" "$P8" run
expect_eq "SC-1 run (as A, with C live and D dead) exits 0" "0" "$CO_RC"
[ "$CO_RC" = 0 ] || printf '%s\n' "$CO_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "SC-2 live C's scratch file stands after the wipe" "yes" \
  "$([ -f "$P8/.bionic/tmp/scratch/$TS_SID_C/w-c/keep.txt" ] && echo yes || echo no)"
expect_eq "SC-3 A's live agent's scratch file stands after the wipe" "yes" \
  "$([ -f "$P8/.bionic/tmp/scratch/$TS_SID_A/w-live/notes.txt" ] && echo yes || echo no)"
expect_eq "SC-4 …while A's gone agent's folder and dead D's folder are removed" "no|no" \
  "$([ -e "$P8/.bionic/tmp/scratch/$TS_SID_A/w-gone" ] && echo yes || echo no)|$([ -e "$P8/.bionic/tmp/scratch/$TS_SID_D" ] && echo yes || echo no)"
expect_eq "SC-5 …and A's own roster is removed as before, the scratch root the one entry left" "no|1" \
  "$(tmp_file_exists "$P8" roster "$TS_SID_A")|$(tmp_entries "$P8")"

section "LANDINGS — wave-28 T14 (AC-4.5, D18): close-out's continuation prints the run's numbers with each landed row"
# FIXTURE FIDELITY: the events are planted in the run's log in lib/line.sh's `run/v1` shape; the gate store is empty.
# land_section <continuation> -> the lines under `## Landings`, fences and blanks dropped.
land_section() { awk '/^## / { s = ($0 == "## Landings"); next } s && NF && !/^```/ { print }' "$1"; }
land_plant() {  # <project> -> a ready and a queue landing for T1, a git landing for T2
  local rec="$1/$LOG_REL"
  case "$1" in "$SANDBOX"/*) : ;; *) echo "land_plant: refusing outside the sandbox: '$1'" >&2; return 1 ;; esac
  mkdir -p "${rec%/*}"
  printf 'run/v1|ev=ready|row=T1|name=w-T1|commit=%s|branch=wt/01-T1|tree=%s/.worktrees/01-T1|suites=a.test.sh|debt=-|carrier=1:x|at=2026-10-06T10:00:00Z\n' "$LAND_C" "$1" >> "$rec"
  printf 'run/v1|ev=candidate|row=T1|base=%s|commit=%s|tree=%s/.bionic/tmp/landing/1|at=2026-10-06T10:02:00Z\n' "$LAND_C" "$LAND_C" "$1" >> "$rec"
  printf 'run/v1|ev=verdict|row=T1|commit=%s|suite=a.test.sh|result=green|log=/rec/a.log|admitted=1791281100|width=2|at=2026-10-06T10:20:00Z\n' "$LAND_C" >> "$rec"
  printf 'run/v1|ev=published|row=T1|commit=%s|kind=queue|by=-|why=-|at=2026-10-06T10:30:00Z\n' "$LAND_C" >> "$rec"
  printf 'run/v1|ev=published|row=T2|commit=%s|kind=git|by=-|why=-|at=2026-10-06T10:40:00Z\n' "$LAND_C" >> "$rec"
  seal_fixture "$1/$PLAN_REL" "$rec"
}
PLD="$(co_fixture landings1)"; advance_to "$PLD" 8
land_plant "$PLD"
BIONIC_GATE_DIR="$LAND_GATE" run_close "$PLD" run
expect_eq "LAND-1 run exits 0 over a run whose landing record holds two landings" "0" "$CO_RC"
expect_nonempty "LAND-3 precondition: the extractor finds lines under the heading" "$(land_section "$PLD/$CONT_REL")"
expect_eq "LAND-5 …and the heading sits after ## Deferrals and before the Resume instruction" "yes" \
  "$(awk '/^## Deferrals$/ { a = NR } /^## Landings$/ { b = NR } /^## Resume instruction/ { c = NR } END { print (a && b > a && c > b) ? "yes" : "no" }' "$PLD/$CONT_REL")"
PLZ="$(co_fixture landings2)"; advance_to "$PLZ" 8
BIONIC_GATE_DIR="$LAND_GATE" run_close "$PLZ" run
expect_eq "LAND-7 a run whose plan lands rows and holds no landing record exits 0, its continuation the unmeasured line and no row" \
  "0|landings: unmeasured — the landing record holds no line/v1 events" \
  "$CO_RC|$(land_section "$PLZ/$CONT_REL")"
PLE="$(co_fixture landings3)"; advance_to "$PLE" 8
land_plant "$PLE"
mkdir -p "$PLE/${CONT_REL%/*}"
printf '# continuation — hand written\n\n## Deferrals\n\n## Resume instruction\n\nedited by a person\n' > "$PLE/$CONT_REL"
BIONIC_GATE_DIR="$LAND_GATE" run_close "$PLE" run
LAND_MUT="$(mktemp -d "${TMPDIR:-/tmp}/close-out-land-mut.XXXXXX")"
mkdir -p "$LAND_MUT/scripts"; ln -s "$REPO_ROOT/payload/scripts/lib" "$LAND_MUT/scripts/lib"
ln -s "$REPO_ROOT/payload/scripts/card.sh" "$LAND_MUT/scripts/card.sh"
sed 's/^\$(co_landings_section)$//' "$SCRIPT" > "$LAND_MUT/scripts/close-out.sh"
expect_eq "LAND-mut0 the doctored copy differs from the script in exactly one line (the doctor took)" "1" \
  "$(diff "$SCRIPT" "$LAND_MUT/scripts/close-out.sh" | /usr/bin/grep -c '^>')"
PLM="$(co_fixture landings4)"; advance_to "$PLM" 8
land_plant "$PLM"
( cd "$PLM" && HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO_ROOT/payload" BIONIC_CLAUDE_HOME="$SB_HOME/.claude" \
    BIONIC_GATE_DIR="$LAND_GATE" bash "$LAND_MUT/scripts/close-out.sh" "$PLM/$PLAN_REL" run ) > "$SANDBOX/land-mut.out" 2>&1
rm -rf "$LAND_MUT"


section "CLOSED — the closed form says merged into after a merge, and to be pulled into only while a pull request is owed"
# FIXTURE FIDELITY: the task-scale branch is merged into main and deleted by the real git.
# fails-when: a merged branch is called "to be pulled", or an unmerged pull-request branch is called "merged".
cf_branch() {  # <project> -> the branch: line close-out's closed-form prints
  run_close "$1" closed-form
  printf '%s\n' "$CO_OUT" | /usr/bin/grep -m1 '^branch: '
}
PCW="$(co_fixture closed-wave)"
expect_eq "CLOSED-0 precondition: the wave branch is merged into main" "yes" \
  "$(git -C "$PCW" merge-base --is-ancestor wave/01-fixture main && echo yes || echo no)"
expect_eq "CLOSED-1 a merged wave: the closed form says merged into main" "branch: wave/01-fixture merged into main." "$(cf_branch "$PCW")"
PCP="$(mk_task_pr_fixture closed-pr "fix/x")"
expect_eq "CLOSED-2 precondition: the pull-request branch is not merged" "no" \
  "$(git -C "$PCP" merge-base --is-ancestor fix/x main && echo yes || echo no)"
git -C "$PCP" merge -q --no-edit fix/x >/dev/null 2>&1
expect_eq "CLOSED-4 precondition: the real merge put the branch into main" "yes" \
  "$(git -C "$PCP" merge-base --is-ancestor fix/x main && echo yes || echo no)"
expect_eq "CLOSED-5 after the pull request merges, the closed form says merged into main" "branch: fix/x merged into main." "$(cf_branch "$PCP")"
PCP_WT="$(git -C "$PCP" worktree list --porcelain | awk '/^worktree /{ w = substr($0, 10) } $0 == "branch refs/heads/fix/x" { print w }')"
[ -z "$PCP_WT" ] || git -C "$PCP_WT" checkout -q --detach
git -C "$PCP" branch -q -d fix/x
expect_eq "CLOSED-6 precondition: the merged branch is deleted" "no" "$(git -C "$PCP" rev-parse --verify -q fix/x >/dev/null && echo yes || echo no)"
expect_eq "CLOSED-7 …and a deleted merged branch still says merged into main, never to be pulled" "branch: fix/x merged into main." "$(cf_branch "$PCP")"

finish
