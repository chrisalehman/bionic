#!/bin/bash
# tests/landing-line-1.test.sh — the landing line, part 1 of 3; parts 2 and 3 are tests/landing-line-2.test.sh and tests/landing-line-3.test.sh.
# Usage: bash tests/landing-line-1.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/fixed-reading.sh"

ll_carrier_env

section "§READY: ready is one verb and the writer's last act (AC-1.1)"
world_cost a.test.sh 5 0.5 5; world_cost b.test.sh 5 0.5 5
RR="$(ll_rworld)"; HR="$(ll_head "$RR")"; T1R="$(git -C "$RR/.worktrees/T1" rev-parse HEAD)"
: > "$(world_verbs)"
ll_verb "$RR" T1
KR="$(ll_ev "$RR" candidate | head -1)"; KR="$(ll_field "$KR" commit)"
expect_eq "(r1) ready exits 0" "0" "$LL_RC"
expect_nonempty "(r1-pre) a candidate was built" "$KR"
expect_regex "(r2) the entry: the ready event, with the row, the roster name, the debt, the session of its launch line, the debt's token and its time" \
  "^run/v1\\|ev=ready\\|row=T1\\|name=wx-T1\\|commit=${T1R}\\|branch=wt/T1\\|tree=${RR}/.worktrees/T1\\|debt=-\\|sid=${WORLD_SID}\\|until=-\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" \
  "$(ll_ev "$RR" ready | log_untag)"
expect_eq "(r2) …and it is the first line the landing wrote to the log" "ready" "$(ll_acts "$RR" | head -1 | cut -d'|' -f2 | sed 's/^ev=//')"
expect_eq "(r3) the verb log holds the one verb, ready" "ready" "$(cat "$(world_verbs)")"
expect_eq "(r4) the branch is the candidate: the row merged onto the accepted head" "$KR $HR $T1R" \
  "$(ll_head "$RR") $(git -C "$RR" rev-parse "$KR^1") $(git -C "$RR" rev-parse "$KR^2")"
expect_eq "(r4) …published on its quick checks: the published line names no suites, and no verdict or test log is written" "none||" \
  "$(ll_field "$(ll_ev "$RR" published)" suites)|$(ll_ev "$RR" verdict)|$(ls "$RR/.bionic/docs/record/wave-x/line" 2>/dev/null | grep -F "${KR:0:12}")"
line_event "$(ll_plan "$RR")" verdict row=T1 commit=- suite=a.test.sh result=green log=- >/dev/null
expect_eq "(r4-pre) the verdict reader reads a verdict once one is written in that log" "1" "$(ll_ev "$RR" verdict | grep -c '|suite=a.test.sh|')"
expect_false "(r4) …and the landing tree's hold is freed" test -e "$RR/.bionic/tmp/landing/1.held"
RR2="$(ll_world)"
ll_launch "$RR2" T1 'a, b.test.sh' lands_red='b.test.sh until T9'
ll_verb "$RR2" T1
expect_eq "(r5) the debt is read off the launch line, and the candidate names no suites though its line names a and b" "b.test.sh|0|" \
  "$(ll_field "$(ll_ev "$RR2" ready)" debt)|$LL_RC|$(ll_field "$(ll_ev "$RR2" candidate | tail -1)" suites)"
expect_eq "(r5) …and no suite is run on the candidate: no verdict, and the declared suite stands owed as a debt" "|1" \
  "$(ll_ev "$RR2" verdict)|$(ll_ev "$RR2" admitted | grep -c '|suite=b.test.sh|')"
line_event "$(ll_plan "$RR2")" verdict row=T1 commit=- suite=b.test.sh result=green log=- >/dev/null
expect_eq "(r5-pre) …the verdict reader reads one once it is written in that log" "1" "$(ll_ev "$RR2" verdict | grep -c '|suite=b.test.sh|')"
RR3="$(ll_world)"
printf '%s|row=T1\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$RR3")")" \
  >> "$RR3/.bionic/tmp/roster-$WORLD_SID.state"
ll_verb "$RR3" T1
expect_eq "(r6) a launch line naming no suite: it lands on the quick checks alone (exit 0), no suite run" \
  "0|none|0" "$LL_RC|$(ll_field "$(ll_ev "$RR3" published)" suites)|$(ll_ev "$RR3" verdict | grep -c . || :)"
expect_contains "(r6) …saying so" "on the quick checks alone: the whole suite runs alone on a quiet machine:" "$LL_OUT"
# A RUN OPEN AT UPGRADE: a launch row written before the list was deleted carries its fields, appended as such a row
# held them; the landing reads no list off it.
RR4="$(ll_world)"
printf '%s|suites_allowed=a.test.sh|suites_source=declared\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 \
  agent_id=b00T1 plan="$(ll_plan "$RR4")")" >> "$RR4/.bionic/tmp/roster-$WORLD_SID.state"
ll_verb "$RR4" T1
expect_eq "(r6b) a launch row from before the upgrade (suites_allowed=, no row=) lands by ready (exit 0)" "0" "$LL_RC"
expect_eq "(r6b) …on the quick checks alone: the suites it allowed are not run" "none|0" \
  "$(ll_field "$(ll_ev "$RR4" published)" suites)|$(ll_ev "$RR4" verdict | grep -c . || :)"

ll_roster() { printf '%s/.bionic/tmp/roster-%s.state' "$1" "$WORLD_SID"; }
ll_wrow() {
  local r="$1"
  shift
  printf '%s\n' "$(roster_row_fixture session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$r")" \
    "$@")" >> "$(ll_roster "$r")"
}
ll_verdicts() {
  local k
  k="$(ll_field "$(ll_ev "$1" candidate | head -1)" commit)"
  ll_ev "$1" verdict | grep -F "|commit=${k}|" | sed 's/.*|suite=\([^|]*\)|result=\([^|]*\)|.*/\1:\2/' | tr '\n' ' ' | sed 's/ $//'
}
RM3="$(ll_world)"
ll_wrow "$RM3" status=identified adopted_from=99999999-0000-4000-8000-000000000000
ll_redsuite "$RM3" T1 b
ll_verb "$RM3" T1
expect_eq "(r6g) an adopted row (adopted_from=, no launch row) stands as the launch row: it lands on its quick checks, its red b never run" \
  "0|1|" "$LL_RC|$(ll_ev "$RM3" published | grep -c '|row=T1|')|$(ll_verdicts "$RM3")"
line_event "$(ll_plan "$RM3")" verdict row=T1 "commit=$(ll_field "$(ll_ev "$RM3" candidate | head -1)" commit)" suite=b.test.sh result=red log=- >/dev/null
expect_eq "(r6g-pre) …the verdict reader reads one once it is written at that candidate" "b.test.sh:red" "$(ll_verdicts "$RM3")"
RM3b="$(ll_world)"
grep -v '|name=wx-T1|' "$(ll_roster "$RM3b")" > "$(ll_roster "$RM3b").n" && mv "$(ll_roster "$RM3b").n" "$(ll_roster "$RM3b")"
ll_verb "$RM3b" T1
expect_eq "(r6g) …while a roster with no row of the agent is refused no-launch-row (exit 2)" "2" "$LL_RC"
expect_contains "(r6g) …naming the row" "REFUSED reason=no-launch-row row=T1 roster=" "$LL_OUT"
ll_wrow "$RM3b" status=identified adopted_from=99999999-0000-4000-8000-000000000000
ll_verb "$RM3b" T1
expect_eq "(r6g) …and the same tree with an adopted row of the agent lands (exit 0)" "0" "$LL_RC"
K3B="$(ll_field "$(ll_ev "$RM3b" published)" commit)"
expect_nonempty "(r6g2-pre) the adopted row's landing was published" "$K3B"
expect_contains "(r6g2) the adopted-only row's landing is marked on its roster row (the mark reads the row the wall reads)" "|landed=${K3B}|" \
  "$(grep '|name=wx-T1|' "$(ll_roster "$RM3b")" | tail -1)"
expect_contains "(r6g2) …and the owed line is printed, naming the agent" "owed: stop wx-T1" "$LL_OUT"
# The launch line is wx-T1; the agent's latest row carries the same id as wx-T1b, so the mark goes to wx-T1b's row, never the launch
# line's name.
# fails-when: the landing is marked on wx-T1 while wx-T1b, the writer the landing was held to, carries none.
RM3c="$(ll_world)"
grep -v '|name=wx-T1|' "$(ll_roster "$RM3c")" > "$(ll_roster "$RM3c").n" && mv "$(ll_roster "$RM3c").n" "$(ll_roster "$RM3c")"
ll_wrow "$RM3c" status=intended
printf '%s\n' "$(roster_row_fixture session="$WORLD_SID" name=wx-T1b agent_id=b00T1 plan="$(ll_plan "$RM3c")" \
  status=identified adopted_from=99999999-0000-4000-8000-000000000000)" \
  >> "$(ll_roster "$RM3c")"
ll_verb "$RM3c" T1
K3C="$(ll_field "$(ll_ev "$RM3c" published)" commit)"
expect_eq "(r6g3-pre) the row whose id moved to wx-T1b lands (exit 0)" "0" "$LL_RC"
expect_nonempty "(r6g3-pre) …and its landing was published" "$K3C"
expect_contains "(r6g3) the landing is marked on wx-T1b, the writer the landing was held to" "|landed=${K3C}|" \
  "$(grep '|name=wx-T1b|' "$(ll_roster "$RM3c")" | tail -1)"
expect_eq "(r6g3) …and the launch line's name carries no mark (r6g3 is the positive, same roster)" "" \
  "$(grep '|name=wx-T1|' "$(ll_roster "$RM3c")" | grep -F "|landed=${K3C}|")"
expect_eq "(r6k) the suite-name parser: names, paths, run.sh, none" \
  "a.test.sh|a.test.sh,b.test.sh|tests/a.test.sh|none|FAIL|FAIL|FAIL" \
  "$(_line_suites a)|$(_line_suites 'a.test.sh, b')|$(_line_suites tests/a.test.sh)|$(_line_suites 'none docs')|$(_line_suites run.sh || echo FAIL)|$(_line_suites 'a.b' || echo FAIL)|$(_line_suites -x || echo FAIL)"
expect_eq "(r6k2) …a path keeps its directories, one spelling per file; no .., no absolute path, no empty or . directory" \
  "tests/a.test.sh|./a.test.sh|d/x.test.sh,x.test.sh|FAIL|FAIL|FAIL|FAIL|FAIL" \
  "$(_line_suites './tests/a, tests/a.test.sh')|$(_line_suites ./a)|$(_line_suites 'd/x x')|$(_line_suites ../a.test.sh || echo FAIL)|$(_line_suites /d/a.test.sh || echo FAIL)|$(_line_suites d//a.test.sh || echo FAIL)|$(_line_suites d/./a.test.sh || echo FAIL)|$(_line_suites d/run.sh || echo FAIL)"

section "§KEY: a suite's gate key is its path, bare in tests/, so the writer's run and the landing share a history; booked.sh keys a command by its text"
ky_key() { ( cd "$WORLD_ROOT" && . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && . "$REPO/payload/scripts/lib/line.sh" 2>/dev/null && _line_gate_key "$1" ); }
KW="$(ll_world)"
KH=": flag-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
KHE='`'"${KH// /%20}"'`'
expect_eq "(k-name) a suite in tests/ is keyed by its bare name, given either way; a backticked entry is no suite, so the hand landing refuses it" \
  "a.test.sh|a.test.sh|FAIL" \
  "$(ky_key a.test.sh)|$(ky_key tests/a.test.sh)|$(_line_suites "$KHE" || echo FAIL)"
expect_eq "(k-name) …and its gate key is no command's: no checksum in it" "0" "$(ky_key "$KHE" | /usr/bin/grep -c '#' || :)"
( cd "$KW" && bash "$REPO/payload/scripts/booked.sh" -- "$KH" >/dev/null 2>&1 )
expect_true "(ky5) a run of a command by booked.sh asks the gate under its text's key, 40 readable characters and the checksum" \
  /usr/bin/grep -qsxF "key=$(line_cmd_key "$KH")" "$BIONIC_GATE_DIR"/requests/*
( cd "$KW" && bash "$REPO/payload/scripts/booked.sh" --stamp-dir . --suites t/x.mjs -- true >/dev/null 2>&1 )
expect_eq "(ky6) a file outside tests/ is keyed by its path, in booked.sh's request and stamp too" "t/x.mjs|1|1" \
  "$(ky_key t/x.mjs)|$(cat "$BIONIC_GATE_DIR"/requests/[0-9]* | /usr/bin/grep -cx key=t/x.mjs)|$(/usr/bin/grep -c '|suites=t/x.mjs|' "$KW/.git/bionic-stamps")"

section "§GUARD (ready half): a row that commits .bionic is refused before any landing tree (AC-14.1)"
RU="$(ll_rworld)"; HU="$(ll_head "$RU")"
git -C "$RU/.worktrees/T1" add -f .bionic && git -C "$RU/.worktrees/T1" commit -qm "T1: the link, committed"
TU="$(git -C "$RU/.worktrees/T1" rev-parse HEAD)"
ll_verb "$RU" T1
expect_eq "(u1) ready exits 1" "1" "$LL_RC"
expect_eq "(u1) …printing GUARD, the path and the commit first" "GUARD T1 .bionic $TU" "$(printf '%s\n' "$LL_OUT" | head -1)"
expect_false "(u1) …before any landing tree exists" test -e "$RU/.bionic/tmp/landing"
RU2="$(ll_rworld)"; HU2="$(ll_head "$RU2")"
git -C "$RU2/.worktrees/T1" add -f .bionic && git -C "$RU2/.worktrees/T1" commit -qm "T1: the link, committed"
TU2="$(git -C "$RU2/.worktrees/T1" rev-parse HEAD)"
LL_MUTANT='/_line_guard /d' LL_MUTANT_FN=_line_ready ll_drive "$RU2" T1 "$WORLD_ROOT/u-T1.out"
ll_wait_file "$WORLD_ROOT/u-T1.out.rc" 300
expect_true "(u2m) MUTANT the ready guard removed: a landing tree is built first (the row can fail)" test -d "$RU2/.bionic/tmp/landing/1"
expect_eq "(u2m) …and the publish's own guard still refuses it, its check named and then GUARD, nothing published" \
  "2 CHECK T1 guard refused GUARD T1 .bionic $TU2 $HU2" \
  "$(cat "$WORLD_ROOT/u-T1.out.rc" 2>/dev/null) $(head -2 "$WORLD_ROOT/u-T1.out" | paste -sd' ' -) $(ll_head "$RU2")"

section "§WINDOW: the hand-holds count is read over a window, every source by its own time"
ww_report() {
  local root="$1"; shift
  ( cd "$root" && CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" \
      bash "$BIONIC_HOOKS_DIR/session-poker.sh" landing-report --hand-holds "$@" "$(ll_plan "$root")" 2>/dev/null )
}
ww_hh() { ww_report "$@" | grep '^hand-holds: '; }
ww_ends() { ww_report "$@" | grep '^hand-holds window: '; }
ww_put() { LOG_AT="$2" bash -c '. "$1/run.sh" && . "$1/proof.sh" && "${@:2}"' _ "$REPO/payload/scripts/lib" "$3" "$(ll_plan "$1")" "${@:4}"; }
ww_poke() {
  local root="$1"; shift
  ( cd "$root" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" \
      bash "$BIONIC_HOOKS_DIR/session-poker.sh" "$@" 2>&1 )
}
WW_C="$(printf 'c%.0s' $(seq 40))"
WW_D="$(printf 'd%.0s' $(seq 40))"
ww_pub() { printf 'run/v1|ev=published|row=%s|commit=%s|kind=%s|by=-|why=-|at=%s\n' "$1" "$WW_C" "$2" "$3"; }
ww_seal() { seal_fixture "$(ll_plan "$1")" "$(ll_log "$1")"; }

RW1="$(ll_world)"
ww_pub T1 hand 2026-10-20T10:00:00Z >> "$(ll_log "$RW1")"
ww_seal "$RW1"
expect_eq "WINDOW-1 a hand landing before the window reads by-hand=0" \
  "hand-holds: total=0 · acts=0 · by-hand=0 · stop-runs=0 · declines=0 · lifts=0 · holds=0 · extensions=0 · waivers=0 · second-regressions=0 · adoptions=0 · fixed=0 · needs-you=0 · unplaced=0" \
  "$(ww_hh "$RW1" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"
expect_contains "WINDOW-1a …and a window that opens before the landing counts it: the record is read, the window moved it" \
  "hand-holds: total=1 · acts=1 · by-hand=1 · " "$(ww_hh "$RW1" --since 2026-10-20T09:00:00Z --until 2026-10-20T13:00:00Z)"

RW2="$(ll_world)"; WW_RD="$(dirname "$(run_address "$(ll_plan "$RW2")")")"; mkdir -p "$WW_RD"
WW_PL="$(ll_plan "$RW2")"; WW_RO="$RW2/.bionic/tmp/roster-$WORLD_SID.state"
for t in 10:30 12:30 14:30; do
  ww_pub "T9${t%%:*}" hand "2026-10-20T$t:00Z"
  printf 'run/v1|ev=hand|what=stop-run|request=2%s|who=fixture:w-T3|kind=whole|key=tests/run.sh|by=fixture|why=parked|at=2026-10-20T%s:00Z\n' "${t%%:*}" "$t"
done >> "$(ll_log "$RW2")"
ww_pub T1 queue 2026-10-20T10:00:00Z >> "$(ll_log "$RW2")"
ww_hand() { printf 'run/v1|ev=hand|by=fixture|name=%s|what=%s|why=%s|at=%s\n' "$2${t%%:*}" "$1" "$3" "2026-10-20T$t:00Z"; }
for t in 10:30 12:30 14:30; do
  ww_hand amend w-a "widen the files"; ww_hand hold w-b "waiting on the reader"
  ww_hand extend w-c "more work"; ww_hand adopt w-d "the session was cleared"
done >> "$(ll_log "$RW2")"
ww_seal "$RW2"
# A roster row's audit keys with no event beside them are no act: inside the window, and counted nowhere.
{ roster_row_fixture status=identified name=w-x agent_id=ax plan="$WW_PL" amended="2026-10-20T12:30:00Z widen the files"
  roster_row_fixture status=identified name=w-x agent_id=ax plan="$WW_PL" held="2026-10-20T12:30:00Z waiting fp=1-2-3"
  roster_row_fixture status=identified name=w-x agent_id=ax plan="$WW_PL" extended="2026-10-20T12:30:00Z more work"
  roster_row_fixture status=identified name=w-y agent_id=ay source=adopted adopted_from=old-sid plan="$WW_PL"; } >> "$WW_RO"
for t in 09:00:00 10:30:00 12:30:00 14:30:00; do
  ww_put "$RW2" "2026-10-20T${t}Z" proof_event kind=regression "head=$WW_D" "evidence=record/wave-x/floor-${t%%:*}.log"; done
n=0; for q in adversarial structure evidence; do n=$((n + 1)); t="$(echo 10:30 12:30 14:30 | cut -d' ' -f$n)"
  ww_put "$RW2" "2026-10-20T$t:00Z" proof_waiver_event "question=$q" "head=$WW_D" by="$GIT_AUTHOR_NAME" "said=waive it"
  ww_put "$RW2" "2026-10-20T$t:00Z" proof_waiver_event "ac=AC-1.$n" "by=$GIT_AUTHOR_NAME" "said=waive the row"
  ww_put "$RW2" "2026-10-20T$t:00Z" proof_finding_event "ref=record/wave-x/rev.md#$n" to=fixed row=T1 by="$GIT_AUTHOR_NAME"; done
expect_eq "WINDOW-1c-0 precondition: the run's log holds the four regression proofs, six waivers (three of a question, three of a criterion) and three moves to fixed" "4/3/3/3" \
  "$(grep -c '|ev=proof|kind=regression|' "$(ll_log "$RW2")")/$(grep -c '|ev=waiver|question=' "$(ll_log "$RW2")")/$(grep -c '|ev=waiver|ac=' "$(ll_log "$RW2")")/$(grep -c '|ev=finding|.*|to=fixed|' "$(ll_log "$RW2")")"
expect_eq "WINDOW-1c a wide window reads three of every kind, the old log's amends in acts= only, the adoptions placed by their events, the regressions past the first" \
  "hand-holds: total=27 · acts=18 · by-hand=3 · stop-runs=3 · declines=0 · lifts=0 · holds=3 · extensions=3 · waivers=6 · second-regressions=3 · adoptions=3 · fixed=3 · needs-you=0 · unplaced=0" \
  "$(ww_hh "$RW2" --since 2026-10-20T08:00:00Z --until 2026-10-20T16:00:00Z)"
WW_1D="hand-holds: total=9 · acts=6 · by-hand=1 · stop-runs=1 · declines=0 · lifts=0 · holds=1 · extensions=1 · waivers=2 · second-regressions=1 · adoptions=1 · fixed=1 · needs-you=0 · unplaced=0"
expect_eq "WINDOW-1d …and the window 11:00 to 13:00 reads one of each, every source filtered by its own time" \
  "$WW_1D" "$(ww_hh "$RW2" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"
rm -f "$WW_RO"
expect_eq "WINDOW-1e …and with the rosters gone, as a close leaves them, the line is the same: each of the four kinds is read from its event" \
  "$WW_1D" "$(ww_hh "$RW2" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"
t=12:45; ww_hand amend w-a "widen the files" >> "$(ll_log "$RW2")"; ww_seal "$RW2"
expect_eq "WINDOW-1f …and an old log's second amend of one agent for one reason at another time is a second act in acts=, and in no total" \
  "$(printf '%s\n' "$WW_1D" | sed 's/acts=6 /acts=7 /')" "$(ww_hh "$RW2" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"

RW5="$(ll_world)"
printf 'run/v1|ev=hand|what=bypass|act=ran the gate by hand|by=fixture|why=the gate was down|at=2026-10-20T12:00:00Z\n' >> "$(ll_log "$RW5")"
printf 'run/v1|ev=hand|what=end|why=stop the run|session=fixture|at=2026-10-20T12:10:00Z\n' >> "$(ll_log "$RW5")"
ww_seal "$RW5"
expect_eq "WINDOW-4 a bypass and an end in the window read by-hand=1 and stop-runs=1, and total=2" \
  "hand-holds: total=2 · acts=2 · by-hand=1 · stop-runs=1 · declines=0 · lifts=0 · holds=0 · extensions=0 · waivers=0 · second-regressions=0 · adoptions=0 · fixed=0 · needs-you=0 · unplaced=0" \
  "$(ww_hh "$RW5" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"
expect_contains "WINDOW-4a …and a window that closes before both reads neither" \
  "hand-holds: total=0 · acts=0 · by-hand=0 · stop-runs=0 · " "$(ww_hh "$RW5" --since 2026-10-20T09:00:00Z --until 2026-10-20T11:00:00Z)"

# fails-when: a follower's green past the first counts as a whole run made by hand, or one made by hand and registered does not.
ww_whole() {  # <root> <at> <head> <log's name> <starter> -> a green whole run's two lines, by the writers the follower and proof-add use
  LOG_AT="$2" bash -c '. "$1/run.sh" && . "$1/proof.sh" && bionic_need line.sh line_run_event || exit 1
    l="record/wave-x/$4-$3.log"; line_run_event "$(line_record "$2")" "log=$l" "head=$3" dirty=0 rc=0 sha256=x "starter=$5" \
      && proof_event "$2" kind=regression "head=$3" "evidence=$l" rc=0' _ "$REPO/payload/scripts/lib" "$(ll_plan "$1")" "${@:3}"
}
ww_second() { ww_hh "$RW8" --since 2026-10-20T09:00:00Z --until 2026-10-20T14:00:00Z | grep -oE 'total=[0-9]+|second-regressions=[0-9]+' | paste -sd' ' -; }
RW8="$(ll_world)"
ww_whole "$RW8" 2026-10-20T10:00:00Z "$WW_C" follow follower; ww_whole "$RW8" 2026-10-20T11:00:00Z "$WW_D" follow follower
expect_eq "WINDOW-5 two versions the follower ran green: two proofs, and no whole run by hand" "2|total=0 second-regressions=0" \
  "$(grep -c '|ev=proof|kind=regression|' "$(ll_log "$RW8")")|$(ww_second)"
ww_whole "$RW8" 2026-10-20T12:00:00Z "$WW_D" by-hand orchestrator; ww_whole "$RW8" 2026-10-20T13:00:00Z "$WW_C" follow follower
expect_eq "WINDOW-5a …a whole run made by hand past them is counted once, and the follower's next green adds none" \
  "4|total=1 second-regressions=1" "$(grep -c '|ev=proof|kind=regression|' "$(ll_log "$RW8")")|$(ww_second)"

RW4="$(ll_world)"; WW_RD4="$(dirname "$(run_address "$(ll_plan "$RW4")")")"
{ printf 'run/v1|ev=approval|key=step3|by=fixture|said=1|at=2026-10-20T11:00:00Z\n'; ww_pub T9 hand 2026-10-20T11:30:00Z; } >> "$(ll_log "$RW4")"
ww_seal "$RW4"
ww_times() { printf '%s\n' "$1" | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{5,8}Z' | paste -sd' ' -; }
WW_E4="$(ww_ends "$RW4")"
expect_contains "WINDOW-3 with no delivered: time the ends line runs the window to now" "until now: the run's log holds no delivery yet" "$WW_E4"
expect_eq "WINDOW-3a …and prints one time, the start: the plan's approval, never an end" \
  "2026-10-20T11:00:00Z" "$(ww_times "$WW_E4")"
expect_contains "WINDOW-3b …and the counts read from the approval to now: the hand landing after it counts" \
  "hand-holds: total=1 · acts=1 · by-hand=1 · stop-runs=0 · declines=0 " "$(ww_hh "$RW4")"
printf '# page\n\n## Replay\n\nrelease-approval/v1|plan=%s|head=%s|at=2026-10-20T11:20:00Z|decisions=1\n' "$(ll_plan "$RW4")" "$WW_C" > "$WW_RD4/release-approval-cccccccc.md"
WW_E4="$(ww_ends "$RW4")"
expect_eq "WINDOW-3c a release approval page is no end: the ends line still prints the start alone and runs to now" \
  "2026-10-20T11:00:00Z|1" "$(ww_times "$WW_E4")|$(printf '%s\n' "$WW_E4" | grep -c 'until now')"
expect_contains "WINDOW-3d …and the hand landing after the page is counted: the card does not stop the count" \
  "hand-holds: total=1 · acts=1 · by-hand=1 · " "$(ww_hh "$RW4")"
LOG_AT=2026-10-20T11:40:00Z bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_step_event "$2" 9 "delivered=2026-10-20T11:40Z wave-x"' _ \
  "$REPO/payload/scripts/lib" "$(ll_plan "$RW4")"
ww_pub T10 hand 2026-10-20T11:40:30Z >> "$(ll_log "$RW4")"
ww_pub T11 hand 2026-10-20T11:41:00Z >> "$(ll_log "$RW4")"
ww_seal "$RW4"
WW_E4="$(ww_ends "$RW4")"
expect_eq "WINDOW-3e with a delivered: time the ends line prints both ends, the start and the plan's delivered: time, named as such" \
  "2026-10-20T11:00:00Z 2026-10-20T11:40Z|1" "$(ww_times "$WW_E4")|$(printf '%s\n' "$WW_E4" | grep -c 'until 2026-10-20T11:40Z (delivered:)')"
expect_contains "WINDOW-3f …and the count reaches through the delivered minute: the act at 11:40:30 counts, the one at 11:41 does not" \
  "hand-holds: total=2 · acts=2 · by-hand=2 · " "$(ww_hh "$RW4")"
section "§MOVED: a finding moved to fixed is placed by its time against the landing it names"
# A move to fixed written before <T> lands is the landing's own business, outside the count; one written after <T> landed is a hand
# marking a fix, inside it. The events stand after-first in the log, so a placement by line order reads them wrong.
# fails-when: a move a minute before its landing counts, or one a minute after does not.
RW6="$(ll_world)"
ww_pub T2 queue 2026-10-20T12:00:00Z >> "$(ll_log "$RW6")"
ww_seal "$RW6"
ww_put "$RW6" 2026-10-20T12:01:00Z proof_finding_event "ref=record/wave-x/rev.md#2" to=fixed row=T2 by="$GIT_AUTHOR_NAME"
ww_put "$RW6" 2026-10-20T11:59:00Z proof_finding_event "ref=record/wave-x/rev.md#1" to=fixed row=T2 by="$GIT_AUTHOR_NAME"
ww_put "$RW6" 2026-10-20T12:30:00Z proof_finding_event "ref=record/wave-x/rev.md#3" to=fixed row=T9 by="$GIT_AUTHOR_NAME"
expect_eq "MOVED-0 precondition: the run's log holds the three moves and T2's one landing" "3|1" \
  "$(grep -c '|ev=finding|.*|to=fixed|' "$(ll_log "$RW6")")|$(grep -c '|ev=published|row=T2|' "$(ll_log "$RW6")")"
expect_eq "MOVED-1 the move a minute after T2 landed counts, the one a minute before does not, the one naming a row never landed is unplaced" \
  "hand-holds: total=1 · acts=0 · by-hand=0 · stop-runs=0 · declines=0 · lifts=0 · holds=0 · extensions=0 · waivers=0 · second-regressions=0 · adoptions=0 · fixed=1 · needs-you=0 · unplaced=1" \
  "$(ww_hh "$RW6" --since 2026-10-20T09:00:00Z --until 2026-10-20T14:00:00Z)"
RW7="$(ll_world)"
ww_pub T2 queue 2026-10-20T12:00:00Z >> "$(ll_log "$RW7")"
ww_seal "$RW7"
ww_put "$RW7" 2026-10-20T11:59:00Z proof_finding_event "ref=record/wave-x/rev.md#1" to=fixed row=T2 by="$GIT_AUTHOR_NAME"
expect_contains "MOVED-2 …and the move before the landing alone, inside the same window, reads fixed=0 and nothing unplaced" \
  "fixed=0 · needs-you=0 · unplaced=0" "$(ww_hh "$RW7" --since 2026-10-20T09:00:00Z --until 2026-10-20T14:00:00Z)"

RW9="$(ll_world)"
ww_pub T2 queue 2026-10-20T12:00:00Z >> "$(ll_log "$RW9")"
ww_seal "$RW9"
ww_put "$RW9" 2026-10-20T12:01:00Z proof_finding_event "ref=record/wave-x/rev.md#2" to=fixed row=T2 by="$GIT_AUTHOR_NAME"
ww_put "$RW9" 2026-10-20T12:02:00Z proof_finding_event "ref=record/wave-x/rev.md#4" to=fixed row=T2 by=landing "landing=$WW_C"
expect_contains "MOVED-3 a move the landing wrote (by=landing) is its settlement: beside a hand move after the landing, fixed=1" \
  "fixed=1 · needs-you=0 · unplaced=0" "$(ww_hh "$RW9" --since 2026-10-20T09:00:00Z --until 2026-10-20T14:00:00Z)"

section "§ORDER: the reader rule and the numbers re-renderer read one publish order"
# The log here holds two landings alone: the release row's and T2's.
# fails-when: one reader is changed and the other is not: the two disagree on the release row, or on which line came first.
RW8="$(ll_world)"; WW_P8="$(ll_plan "$RW8")"
awk '{ print } /^\| T2 \| 4 \| build / { print "| D7 | 7 | doc | the release | — | 10 | REQ-1 | CHANGELOG.md | — |" }' \
  "$WW_P8" > "$WW_P8.o" && mv "$WW_P8.o" "$WW_P8"
ww_order() {
  ( bionic_need units.sh units_rows || exit 9
    printf '%s|%s' "$(_units_publish_order "$(ll_plan "$1")" "$(units_rows "$(ll_plan "$1")")" | tr ' ' '\n' | LC_ALL=C sort | paste -sd' ' -)" \
      "$(_line_release_landed "$(ll_plan "$1")" "$(run_address "$(ll_plan "$1")")" 2>/dev/null)" )
}
{ ww_pub D7 queue 2026-10-20T10:00:00Z; ww_pub T2 queue 2026-10-20T11:00:00Z; } > "$(ll_log "$RW8")"
ww_seal "$RW8"
expect_eq "ORDER-0 precondition: the plan holds the release row D7, a doc row at step 7, landed" "D7	7	doc" \
  "$( ( bionic_need units.sh units_rows && units_rows "$WW_P8" ) | awk -F'\t' '$1 == "D7" { print $1 "\t" $2 "\t" $3 }')"
expect_eq "ORDER-1 both readers read the release row's event as its landing, and units places it before T2's" \
  "D7=1 T2=2|D7" "$(ww_order "$RW8")"
{ ww_pub T2 queue 2026-10-20T09:00:00Z; ww_pub D7 queue 2026-10-20T10:00:00Z; } > "$(ll_log "$RW8")"
ww_seal "$RW8"
expect_eq "ORDER-2 …and with the two lines swapped, T2 first, both still name D7 and units places T2 first" \
  "D7=2 T2=1|D7" "$(ww_order "$RW8")"
# The record reader refusing, as it does a log no plan joins: the order is refused, never the plan's order put in its place.
# Without pipefail, as a caller's shell may run it, so the exit is the function's own.
expect_eq "ORDER-3 …and with the record's landings unread, units' order exits 2 with nothing, beside ORDER-2's answer" "|rc=2" \
  "$( ( set +o pipefail; bionic_need units.sh units_rows || exit 9; r="$(units_rows "$WW_P8")"; units_record_landings() { return 2; }
      o="$(_units_publish_order "$WW_P8" "$r")"; printf '%s|rc=%s' "$o" "$?" ) )"
section "§KNOWN: the entry's Known limits are rendered from the plan's deferrals, by the verb, on the working branch"
# `known-limits-part <row>` renders the release entry's `### Known limits` from the standing findings that read defer
# (`proof_findings_standing`), one bullet each, its `stated=` sentence unescaped, in the reading's order. The deferrals are
# findings of one adversarial pass, critic.md, registered in the shape `proof-add review` writes; the record holds each
# finding the test defers.
# fails-when: a stated sentence is absent from the part, out of order, still escaped; a line written by hand is kept, or
# another entry's part changes; the part lands after The landing numbers; the commit is
# not the line's, touches more than CHANGELOG.md, or no record line names it; a second render makes a commit; a
# build row, or a deferral with no sentence, is rendered rather than refused.
KL_V=9.9.9
KL_S1='The first limit says "quoted" words, unescaped.'
KL_S2='The second limit is the one registered after it.'
kl_lib() { bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 9; shift; "$@"' _ "$REPO/payload/scripts/lib" "$@"; }
kl_tip() { git -C "$1" rev-parse --verify -q refs/heads/wave/x; }
kl_rec() {  # <root> <n>... -> critic.md, an adversarial pass holding an S3 on finding numbered <n> for each, in that order
  local r="$1" n; shift
  { printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: piece\nfindings: %s\n' "$WW_D" "$WW_C" "$#"
    for n in "$@"; do printf 'finding: %s S3 on lib/x.sh:1 the title of %s\nsentence: %s the limit numbered %s\n' "$n" "$n" "$n" "$n"; done
    printf '\nwhat the reader found\n'; } > "$r/.bionic/docs/record/wave-x/critic.md"
}
# kl_part <root> -> the lines of the ## 9.9.9 entry's ### Known limits on the branch tip, heading excluded
kl_part() {
  git -C "$1" show "$(kl_tip "$1"):CHANGELOG.md" 2>/dev/null | awk -v v="## $KL_V " '
    /^## / { inb = (index($0, v) == 1); inp = 0; next }
    inb && /^### / { inp = ($0 == "### Known limits"); next }
    inb && inp'
}
kl_heads() { git -C "$1" show "$(kl_tip "$1"):CHANGELOG.md" 2>/dev/null | awk -v v="## $KL_V " '/^## / { inb = (index($0, v) == 1); next } inb && /^### / { printf "%s%s", s, $0; s = "|" } END { print "" }'; }
kl_old() { git -C "$1" show "$(kl_tip "$1"):CHANGELOG.md" 2>/dev/null | awk '/^## 9\.9\.8 /, 0'; }
kl_world() {
  local r p
  r="$(ll_world)" || return 1; p="$(ll_plan "$r")"
  awk '{ print } /^working-branch: / && !d { print "release: '"$KL_V"'"; d = 1 }' "$p" > "$p.n" && mv "$p.n" "$p"
  printf '# Changelog\n\n## %s — 2026-10-24\n\n### The work\n\n- one change\n\n### Known limits\n\n- a limit typed by hand\n\n### The landing numbers\n\nthe numbers\n\n## 9.9.8 — 2026-10-01\n\n### Known limits\n\n- an older limit\n' \
    "$KL_V" > "$r/CHANGELOG.md"
  git -C "$r" add CHANGELOG.md && git -C "$r" commit --quiet -m "the entry" || return 1
  awk '{ print } /^\| T2 \| 4 \|/ { print "| T3 | 7 | doc | the entry. The release entry is rendered. | — | 10 | REQ-1 | CHANGELOG.md | — |" }' "$p" > "$p.n" && mv "$p.n" "$p"
  printf '\n## T3 — the entry\n\ncause: the release owes its entry · removed by: the row\n' >> "$p"
  ww_poke "$r" task-add T3 >/dev/null || return 1
  kl_rec "$r" 1 3
  ww_put "$r" 2026-10-20T00:00:00Z proof_event kind=review "head=$(kl_tip "$r")" evidence=record/wave-x/critic.md question=adversarial \
    reader=w-crit result=flag scope=piece || return 1
  ww_put "$r" 2026-10-20T00:00:01Z proof_finding_event ref=record/wave-x/critic.md#1 severity=S3 reach=on to=deferred "title=the first title" "stated=$(printf '%s' "$KL_S1" | sed 's/["\\]/\\&/g')" \
    && ww_put "$r" 2026-10-20T00:00:02Z proof_finding_event ref=record/wave-x/critic.md#3 severity=S3 reach=on to=deferred "title=the second title" "stated=$KL_S2" || return 1
  printf '%s' "$r"
}
RK="$(kl_world)"; PK="$(ll_plan "$RK")"; KL_H="$(kl_tip "$RK")"
expect_eq "(k0) precondition: the standing findings read two deferrals, and the second's sentence is stated" \
  "record/wave-x/critic.md#1 defer|record/wave-x/critic.md#3 defer|$KL_S2" \
  "$(kl_lib proof_findings_standing "$PK" | awk '{ printf "%s%s %s", s, $1, $4; s = "|" }')|$(/usr/bin/grep -F 'critic.md#3|' "$(ll_log "$RK")" | sed -n 's/^.*|stated=\([^|]*\)|.*$/\1/p')"
expect_eq "(k0b) …and the entry on the branch carries the hand's limit" "- a limit typed by hand" "$(kl_part "$RK" | /usr/bin/grep '^- ')"
# `proof_finding_sentence` is the one reader of a finding's stated sentence and of where it is shown: carried at defer,
# offered at any rating while it waits on a call or the orchestrator called it to fix, never otherwise. #9 is a finding no
# event names.
# fails-when: a carried finding's sentence reads never shown, or escaped; a fixed one reads shown, or one still open never shown.
kl_where() { kl_lib proof_finding_sentence "$PK" "record/wave-x/critic.md#$1" "${@:2}" | tr '\t' '>'; }
expect_eq "(k0c) a carried finding's sentence is shown carried, unescaped, by the state given or read from the standing" \
  "carried>$KL_S1|carried>$KL_S2" "$(kl_where 1 defer)|$(kl_where 3)"
expect_eq "(k0d) …an open finding, with no call, asked or called to fix, is offered; a fixed one is never shown" \
  "offered>|offered>|offered>|never>" "$(kl_where 9 unweighed)|$(kl_where 9 asked)|$(kl_where 9 fix)|$(kl_where 9 fixed)"
KL_OUT="$(ww_poke "$RK" known-limits-part T3)"; KL_RC=$?
KL_T="$(kl_tip "$RK")"
expect_eq "(k1) known-limits-part renders the part: exit 0, a commit by the checkout's own author on the old head" "0|$GIT_AUTHOR_NAME <$GIT_AUTHOR_EMAIL>|$KL_H" \
  "$KL_RC|$(git -C "$RK" log -1 --format='%an <%ae>|%P' "$KL_T" 2>/dev/null)"
[ "$KL_RC" = 0 ] || printf '%s\n' "$KL_OUT" | sed 's/^/    | /' | head -8
expect_eq "(k2) …touching CHANGELOG.md alone" "CHANGELOG.md" "$(git -C "$RK" diff --name-only "$KL_H" "$KL_T" 2>/dev/null)"
KL_CODE="$(/usr/bin/grep -rn 'line_reviews_commit' "$BIONIC_HOOKS_DIR" "$BIONIC_SCRIPTS_DIR/payload/scripts" 2>/dev/null | wc -l | tr -d ' ')"
expect_eq "(k2b) the scan of the code finds the commit's maker, and no author name or address of the tool's own beside it" "yes|" \
  "$([ "${KL_CODE:-0}" -gt 0 ] && echo yes)|$(/usr/bin/grep -rnE 'bionic\.invalid|bionic line|bionic close-out' "$BIONIC_HOOKS_DIR" "$BIONIC_SCRIPTS_DIR/payload/scripts" 2>/dev/null)"
expect_eq "(k3) the hand's line is gone; each stated sentence, unescaped, in order" \
  "- $KL_S1|- $KL_S2" "$(kl_part "$RK" | /usr/bin/grep '^- ' | paste -sd'|' -)"
expect_eq "(k4) the part keeps its place before The landing numbers" "### The work|### Known limits|### The landing numbers" "$(kl_heads "$RK")"
expect_contains "(k5) the older entry's part is untouched" "- an older limit" "$(kl_old "$RK")"
expect_contains "(k6) the run's log names the commit as the row's render: a part, with the row that published it and no row" \
  "run/v1|ev=published|part=known-limits|commit=$KL_T|branch=wave/x|tree=$(cd "$RK" && pwd -P)|by=T3|at=" "$(ll_ev "$RK" published | log_untag)"
expect_eq "(k7) the checkout holding the branch is at the commit" "$KL_T" "$(git -C "$RK" rev-parse HEAD)"
ww_poke "$RK" known-limits-part T3 >/dev/null; KL_RC=$?
expect_eq "(k8) a second render finds the part listed: exit 0, no commit" "0|$KL_T" "$KL_RC|$(kl_tip "$RK")"
awk '{ print } $0 == "### Known limits" && !d { getline; print; print "- a bullet typed by hand"; d = 1 }' "$RK/CHANGELOG.md" > "$RK/CHANGELOG.md.n" \
  && mv "$RK/CHANGELOG.md.n" "$RK/CHANGELOG.md" && git -C "$RK" commit --quiet -am h2
KL_T="$(kl_tip "$RK")"
expect_contains "(k12-pre) the hand's bullet is in the part on the branch" "- a bullet typed by hand" "$(kl_part "$RK")"
ww_poke "$RK" known-limits-part T3 >/dev/null; KL_RC=$?
expect_eq "(k12) a typed bullet is not kept: exit 0, one commit" \
  "0|1|- $KL_S1|- $KL_S2" \
  "$KL_RC|$(git -C "$RK" rev-list --count "$KL_T..$(kl_tip "$RK")")|$(kl_part "$RK" | /usr/bin/grep '^- ' | paste -sd'|' -)"
KL_S3='Third.'
kl_rec "$RK" 1 3 5 6
ww_put "$RK" 2026-10-20T00:00:04Z proof_finding_event ref=record/wave-x/critic.md#5 severity=S3 reach=on to=deferred "title=t3" "stated=$KL_S3" \
  && ww_put "$RK" 2026-10-20T00:00:05Z proof_finding_event ref=record/wave-x/critic.md#6 severity=S3 reach=on to=deferred "title=t4" "stated=$KL_S3"
KL_T="$(kl_tip "$RK")"
ww_poke "$RK" known-limits-part T3 >/dev/null; KL_RC=$?
expect_eq "(k12b) a new deferral is drawn after, a sentence two state once: one commit" \
  "0|1|- $KL_S1|- $KL_S2|- $KL_S3" \
  "$KL_RC|$(git -C "$RK" rev-list --count "$KL_T..$(kl_tip "$RK")")|$(kl_part "$RK" | /usr/bin/grep '^- ' | paste -sd'|' -)"
KL_T="$(kl_tip "$RK")"; ww_poke "$RK" known-limits-part T3 >/dev/null
expect_eq "(k12d) a second render changes nothing" "$KL_T" "$(kl_tip "$RK")"
KL_T="$(kl_tip "$RK")"
KL_OUT="$(ww_poke "$RK" known-limits-part T1)"; KL_RC=$?
expect_eq "(k10) a build row is refused, the branch unmoved" "1|$KL_T" "$([ "$KL_RC" -ne 0 ] && echo 1)|$(kl_tip "$RK")"
expect_contains "(k10b) …naming the row's kind" "T1 is a build row" "$KL_OUT"
kl_rec "$RK" 1 3 4 5 6
ww_put "$RK" 2026-10-20T00:00:03Z proof_finding_event ref=record/wave-x/critic.md#4 severity=S3 reach=on to=deferred "title=an unstated one"
KL_OUT="$(ww_poke "$RK" known-limits-part T3)"; KL_RC=$?
expect_eq "(k11) a deferral with no stated sentence is refused, the branch unmoved" "1|$KL_T" "$([ "$KL_RC" -ne 0 ] && echo 1)|$(kl_tip "$RK")"
expect_contains "(k11b) …naming the finding and the verb that states it" "finding-move record/wave-x/critic.md#4 stated '<sentence>'" "$KL_OUT"
# A cause called to ship with no sentence typed carries its reviewer's.
# fails-when: a call to ship drops the reviewer's sentence: line, so the part refuses, or prints the cause's title or twice.
fr_causes "${WW_D:0:10}" "${WW_C:0:10}" structure flag piece "S2 on no lib/x.sh:1" > "$RK/.bionic/docs/record/wave-x/ships.md"
ww_put "$RK" 2026-10-20T00:00:06Z proof_finding_event ref=record/wave-x/critic.md#4 to=defer by=x why=w "stated=$KL_S3"
ww_put "$RK" 2026-10-20T00:00:07Z proof_event kind=review "head=$KL_T" evidence=record/wave-x/ships.md question=structure reader=w-crit result=flag scope=piece
KL_OUT="$(ww_poke "$RK" finding-move record/wave-x/ships.md#1 defer --why 'nobody saves twice')"; KL_RC=$?
ww_poke "$RK" known-limits-part T3 >/dev/null; KL_RC="$KL_RC$?"
expect_eq "(k13) a cause called to ship with no sentence typed (exit 0) stands under Known limits once, in its reviewer's sentence (exit 0)" "00|1" \
  "$KL_RC|$(kl_part "$RK" | /usr/bin/grep -cxF -- '- A save can be lost.')"
[ "$KL_RC" = 00 ] || printf '%s\n' "$KL_OUT" | sed 's/^/    | /' | head -6
# A call made after the entry's numbers draws the list again, a part of the integrate row's and no landing. The numbers
# are a stand-in verb's, which the release check runs.
# fails-when: the old sentence stays, the numbers or the plan change, the commit is another row's or a landing, the release
# check refuses, the release stays approved, a failed commit is not said, or a move to a row leaves the list as it was.
awk '{ print } /^\| T3 \| 7 \|/ { print "| T9 | 8 | integrate | the release. It is merged. | — | 10 | REQ-1 | — | — |" }' "$PK" > "$PK.n" && mv "$PK.n" "$PK"
printf '\n## T9 — the release\n\ncause: unmerged · removed by: the row\n' >> "$PK"; ww_poke "$RK" task-add T9 >/dev/null
mkdir "$RK/hooks" && printf '%s\n' 'printf "\`landing-report --rows\` at %s on %s:\n\n\`\`\`\nrows 0\n\`\`\`\n" "$3" "$5"' > "$RK/hooks/session-poker.sh"
KL_N="$(bash "$RK/hooks/session-poker.sh" release-note --at "$(kl_tip "$RK")" --on 2026-10-24T00:00:00Z)"
N="$KL_N" awk '$0 == "the numbers" { $0 = ENVIRON["N"] } 1' "$RK/CHANGELOG.md" > "$RK/CHANGELOG.md.n" && mv "$RK/CHANGELOG.md.n" "$RK/CHANGELOG.md"
git -C "$RK" add -A && git -C "$RK" commit -qm numbers; KL_T="$(kl_tip "$RK")"; KL_SUM="$(cksum < "$PK")"; : > "$WORLD_ROOT/kl-names"
kl_check() { ( cd "$RK" && unset BIONIC_CHECK_BASE BIONIC_CHECK_HEAD BIONIC_CHECK_RELEASE BIONIC_CHECK_TREE && BIONIC_CHECK_PROJECT="$RK" bash "$REPO/tests/lib/release-check.sh" "$WORLD_ROOT/kl-names" 2>&1 ) | /usr/bin/grep -oE '^(known-limits|landing-numbers): 9\.9\.9 [a-z]+' | paste -sd'|' -; }
kl_lib proof_approval_event "$PK" release by=x "head=$KL_T"
KL_OUT="$(ww_poke "$RK" finding-move record/wave-x/ships.md#1 stated 'A save made twice can be lost.')"; KL_RC=$?; KL_U="$(kl_tip "$RK")"
expect_eq "(k14) a sentence stated after the numbers (exit 0): it alone changes in the entry, by a part of the integrate row's; no new task" \
  "0|-- A save can be lost.|+- A save made twice can be lost.|$KL_SUM|part=known-limits|commit=$KL_U|by=T9" \
  "$KL_RC|$(git -C "$RK" diff -U0 "$KL_T" "$KL_U" | sed 1,5d | paste -sd'|' -)|$(cksum < "$PK")|$(ll_ev "$RK" published | log_untag | tail -n 1 | /usr/bin/grep -oE '(part|commit|by|row)=[^|]*' | paste -sd'|' -)"
expect_eq "(k14c) …the approved release is asked again, its approval cancelled and the call saying so; the release check holds list and numbers" \
  "1|1|known-limits: 9.9.9 carries|landing-numbers: 9.9.9 agrees" "$(kl_lib proof_approved "$PK" release; echo $?)|$(/usr/bin/grep -c 'approval is cancelled' <<< "$KL_OUT")|$(kl_check)"
echo x >> "$RK/CHANGELOG.md"
KL_OUT="$(ww_poke "$RK" finding-move record/wave-x/ships.md#1 fix --why cheap)"; KL_RC="$?|$(kl_tip "$RK")|$(kl_lib proof_findings_standing "$PK" | awk '$1 ~ /ships.md#1$/ { print $4 }')"
git -C "$RK" checkout -q CHANGELOG.md; ww_poke "$RK" finding-move record/wave-x/ships.md#1 fixed T1 >/dev/null
expect_eq "(k14e) a commit that fails is said, the branch unmoved, and the call stands (exit 0); the next move, to a row, takes the sentence out" \
  "0|$KL_U|fix|1|0" "$KL_RC|$(/usr/bin/grep -c 'CHANGELOG.md is changed in' <<< "$KL_OUT")|$(kl_part "$RK" | /usr/bin/grep -c twice)"
# The person's own call is written by the hook after their yes, and it draws the list as the orchestrator's does: typed at
# the prompt, or ruled as the option of a decision that grants it.
# The typed call's ask took D1, so the decision is D2.
# fails-when: after either the entry keeps the sentence of the cause they called to fix, the commit is no part of the
# integrate row's, or a release approved before their call stays approved.
kl_typed() { ( cd "$RK" && env -u CLAUDECODE CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$REPO/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" "$@" 2>&1 ); }
kl_hook() {  # <event> <hook> -> the hook run over the command KL_C, as Claude Code runs it around a call of the lead's
  jq -n --arg s "$WORLD_SID" --arg d "$RK" --arg e "$1" --arg c "$KL_C" '{session_id:$s, cwd:$d, hook_event_name:$e, tool_name:"Bash", tool_input:{command:$c}, tool_use_id:"toolu_kl", tool_response:{}}' \
    | ( cd "$RK" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/$2" >/dev/null 2>&1 )
}
kl_drawn() {  # <sentence> -> whether the entry holds it, the newest published line's part and row, and the commits since KL_T
  printf '%s|%s|%s' "$(kl_part "$RK" | /usr/bin/grep -cxF -- "- $1")" "$(ll_ev "$RK" published | log_untag | tail -n 1 | /usr/bin/grep -oE '(part|by|row)=[^|]*' | paste -sd'|' -)" "$(git -C "$RK" rev-list --count "$KL_T..wave/x")"
}
KL_T="$(kl_tip "$RK")"; kl_lib proof_approval_event "$PK" release by=x "head=$KL_T"
kl_typed finding-move record/wave-x/critic.md#3 fix --why 'my word' --starter person >/dev/null; KL_RC=$?
expect_eq "(k15) a cause the person calls to fix at the prompt (exit 0): the hook after their yes takes its sentence out, one commit, a part of the integrate row's, and the approved release is asked again" \
  "0|0|part=known-limits|by=T9|1|1" "$KL_RC|$(kl_drawn "$KL_S2")|$(kl_lib proof_approved "$PK" release; echo $?)"
KL_OUT="$(ww_poke "$RK" decisions put next 'whether the first limit ships' --holds none "${PUT_PARTS[@]}" --grants '1=finding:record/wave-x/critic.md#1:fix' --grants '2=finding:record/wave-x/critic.md#1:defer')"; KL_RC=$?
KL_T="$(kl_tip "$RK")"; KL_C="bash $BIONIC_HOOKS_DIR/session-poker.sh decisions rule D2 --option 1"
kl_hook PreToolUse bash-walls.sh; KL_OUT="$KL_OUT$(ww_poke "$RK" decisions rule D2 --option 1)"; KL_RC="$KL_RC$?"; kl_hook PostToolUse execution-recorder.sh
expect_eq "(k16) a cause called to fix by the option of a decision the person rules (put and ruled, exit 0 each): its sentence leaves the same way" \
  "00|0|part=known-limits|by=T9|1" "$KL_RC|$(kl_drawn "$KL_S1")"
[ "$KL_RC" = 00 ] || printf '%s\n' "$KL_OUT" | sed 's/^/    | /' | head -8
# fails-when: the hook of a copy laid out as an install is, hooks and scripts at its root, finds no verb to draw the list.
cp -RL "$REPO/payload/." "$WORLD_ROOT/kl-inst"
( BIONIC_HOOKS_DIR="$WORLD_ROOT/kl-inst/hooks"; kl_typed finding-move record/wave-x/critic.md#3 defer --why w --starter person ) >/dev/null; KL_RC=$?
expect_eq "(k17) the person's call from an installed copy (exit 0) puts the sentence back" "0|1" "$KL_RC|$(kl_part "$RK" | /usr/bin/grep -cxF -- "- $KL_S2")"
# A deferral that a row born of it answers: the row born by `task-add --born`, then landed green past the reading's head.
# fails-when: the born-landed finding reads deferred after the landing, or its sentence, drawn before, stays under Known limits.
kl_lib_at() { bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 9; shift; "$@"' _ "$@"; }
RK9="$(kl_world)"; PK9="$(ll_plan "$RK9")"; ww_poke "$RK9" known-limits-part T3 >/dev/null
awk '{ print } /^working-branch: / && !d { print "fix-cap: 3"; d = 1 }' "$PK9" > "$PK9.n" && mv "$PK9.n" "$PK9"
awk '{ print } /^\| T3 \| 7 \|/ { print "| T6 | 4 | build | the first limit. The stale entry is fixed. · born: review | — | 10 | REQ-1 | lib/x.sh | — |" }' "$PK9" > "$PK9.n" && mv "$PK9.n" "$PK9"
printf '\n## T6 — the first limit\n\ncause: the first deferral is cheap to fix · removed by: the row\nchanges: none\n' | plan_fixture_add "$PK9"
ww_put "$RK9" 2026-10-20T00:00:03Z proof_finding_event ref=record/wave-x/critic.md#1 to=fix by=orchestrator "why=the first limit is cheap to fix"
KL9_ADD="$(ww_poke "$RK9" task-add T6 --born record/wave-x/critic.md#1)"; KL9_RC=$?
printf 'fixed\n' > "$RK9/fix.txt"; git -C "$RK9" add fix.txt && git -C "$RK9" commit --quiet -m 'T6: the first limit fixed'
KL9_C="$(kl_tip "$RK9")"; KL9_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
printf 'run/v1|ev=dispatch|row=T6|name=implementor|at=%s\nrun/v1|ev=verdict|row=T6|commit=%s|suite=a.test.sh|result=green|log=/fixture/T6.log|at=%s\nrun/v1|ev=published|row=T6|commit=%s|kind=land|by=-|why=-|at=%s\n' \
  "$KL9_AT" "$KL9_C" "$KL9_AT" "$KL9_C" "$KL9_AT" >> "$(ll_log "$RK9")"
ww_seal "$RK9"
expect_eq "(k9-pre) precondition: the entry holds the first sentence, task-add --born names it (exit 0), the row reads landed" \
  "- $KL_S1|0|1|landed" "$(kl_part "$RK9" | /usr/bin/grep -F "$KL_S1")|$KL9_RC|$(/usr/bin/grep -c '|ev=born|row=T6|.*|finding=record/wave-x/critic.md#1|' "$(ll_log "$RK9")")|$( ( bionic_need units.sh units_rows && units_rows "$PK9" ) | awk -F'\t' '$1 == "T6" { print $10 }')"
[ "$KL9_RC" = 0 ] || printf '%s\n' "$KL9_ADD" | sed 's/^/    | /' | head -6
ww_poke "$RK9" known-limits-part T3 >/dev/null; KL9_KRC=$?
expect_eq "(k9) the born-landed finding reads fixed and Known limits omits its sentence" \
  "record/wave-x/critic.md#1 fixed|record/wave-x/critic.md#3 defer|0|- $KL_S2" \
  "$(kl_lib proof_findings_standing "$PK9" | awk '{ printf "%s%s %s", s, $1, $4; s = "|" }')|$KL9_KRC|$(kl_part "$RK9" | /usr/bin/grep '^- ' | paste -sd'|' -)"
# The mutant reads the move events alone, so a finding no move fixed stays called to fix after its row landed.
KL9_M="$WORLD_ROOT/kl9-mut"; cp -R "$REPO/payload/scripts/lib" "$KL9_M"
sed 's/ || git -C "\$4" merge-base --is-ancestor "\$3" "\$c" 2>\/dev\/null || continue$/ || continue/' "$REPO/payload/scripts/lib/proof.sh" > "$KL9_M/proof.sh"
expect_eq "(k9-m) the plant reads moves alone, and under it the born-landed finding reads fix" "1|record/wave-x/critic.md#1 fix" \
  "$(cmp -s "$REPO/payload/scripts/lib/proof.sh" "$KL9_M/proof.sh" && echo 0 || echo 1)|$(kl_lib_at "$KL9_M" proof_findings_standing "$PK9" | awk 'NR == 1 { print $1, $4 }')"
# The release approval, the sitrep and the tick read the same standing findings over the same world.
# fails-when: the release approval prints the born-landed finding carried, the sitrep's open count is not the standing fix and defer
# lines, or the tick names a finding that reads fixed.
KL9_RA="$(ww_poke "$RK9" release-approval --preview "$PK9")"
KL9_SR="$(ww_poke "$RK9" sitrep "$PK9" | sed -n 's/^findings\.open: \([0-9]*\) .*/\1/p')"
KL9_TICK="$(ww_poke "$RK9" tick | sed -n 's/^poker: FINDING \([^ ]*\) .* \([a-z]*\) ".*/\1 \2/p' | paste -sd'|' -)"
expect_eq "(k9-card) the release approval prints the born-landed finding fixed and the other carried, each in its stated sentence" \
  "2|1|1" \
  "$(printf '%s\n' "$KL9_RA" | sed -n 's/^findings: //p')|$(printf '%s\n' "$KL9_RA" | /usr/bin/grep -c '^finding-fixed: ')|$(printf '%s\n' "$KL9_RA" | /usr/bin/grep -cF "finding-carried: S3 · $KL_S2 · ")"
expect_eq "(k9-sitrep) the sitrep counts one open finding, the standing deferral" "1" "$KL9_SR"
expect_eq "(k9-tick) the tick names the standing deferral alone" "record/wave-x/critic.md#3 defer" "$KL9_TICK"
ww_put "$RK9" "$KL9_AT" proof_finding_event ref=record/wave-x/critic.md#3 to=fixed row=T6 by=x; ww_poke "$RK9" known-limits-part T3 >/dev/null
expect_eq "(k9-none) no deferral left, the entry has no Known limits" "### The work|### The landing numbers" "$(kl_heads "$RK9")"

section "§HEALTH: a landing writes nothing of its row, and the judge's owed set moves with it"
# fails-when: a landing writes its row, or the judge counts a suite closed by a landing that ran none.
# THE WORLD. The working branch's head F carries a whole run's proof in the run's log that left a.test.sh and b.test.sh
# red. T1 lands through ready on its quick checks, running no suite.
hl_lib() { ( . "$REPO/payload/scripts/lib/roots.sh" >/dev/null 2>&1; . "$REPO/payload/scripts/lib/proof.sh" >/dev/null 2>&1 && "$@" ) 2>/dev/null; }
HL="$(ll_world)"; HLP="$(ll_plan "$HL")"; HL_F="$(ll_head "$HL")"
mkdir -p "$HL/.bionic/docs/record/wave-x"
printf 'head=%s dirty=0\nGating: 3 passed, 2 failed\nFailed:\n    - a.test.sh\n    - b.test.sh\nrc=1\n' "$HL_F" > "$HL/.bionic/docs/record/wave-x/whole.log"
hl_lib proof_event "$HLP" kind=regression "head=$HL_F" evidence=record/wave-x/whole.log owed=a.test.sh,b.test.sh
expect_eq "(hl0) precondition: before the landing the judge owes both suites at F" \
  "owed a.test.sh,b.test.sh" "$(hl_lib proof_state "$HLP" "$HL" | tr '\t' ' ')"
hl_own() { awk '/^## / { s = $0 } s == "## Tasks" && /^\| T1 \|/' "$1"; }
HL_OWN="$(hl_own "$HLP")"
ll_launch "$HL" T1 a.test.sh
ll_verb "$HL" T1
expect_eq "(hl1) T1 lands through ready" "0" "$LL_RC"
expect_eq "(hl1c) the landing writes nothing of its row: its Tasks row stands as it was, and it reads landed" \
  "1|$HL_OWN|landed" "$(printf '%s\n' "$HL_OWN" | grep -c .)|$(hl_own "$HLP")|$( ( . "$REPO/payload/scripts/lib/units.sh" >/dev/null 2>&1; units_rows "$HLP" ) | awk -F'\t' '$1 == "T1" { print $10 }')"
[ "$LL_RC" = 0 ] || printf '      ready said: %s\n' "$LL_OUT" | head -20
expect_eq "(hl2) after the landing the judge still owes both suites: a landing runs no test file, so it closes none" \
  "owed a.test.sh,b.test.sh" "$(hl_lib proof_state "$HLP" "$HL" | tr '\t' ' ')"

section "§PARTS: the report splits each landing's wait into queued, gate, suites and rework, and names who held the room"
# fails-when: a return's seconds count in rework and again in queued (pt1); the parts line is missing (pt2); the gate
# is kept without the runs that overlapped it (pg); the 2.7.0 shape's batch and drain lines read as other parts (pto).
# THE LOG, by hand, minutes after 2026-11-03T00:00Z: T1 is checked 2-16 and runs a 3-15. T4 is checked 3-21, asks for
# b at 4 and is admitted at 14 while T1's a holds the room. T3 runs a red 34-37, is returned, ready again at 42, green.
pt_e() { printf '%d' $((1793664000 + $1 * 60)); }
pt_l() { printf 'run/v1|%s|at=2026-11-03T00:%s:00Z\n' "$2" "$1"; }
pt_v() {  # <at mm> <row> <commit> <suite> <result> <asked mm> <admitted mm> [k=v]
  pt_l "$1" "ev=verdict|row=$2|commit=$3|suite=$4|result=$5|log=-|admitted=$(pt_e "$7")|asked=$(pt_e "$6")|behind=-|width=2|${8:-tree=-}"
}
pt_report() { ( cd "$1" && bash -c '. "$1/lib/line.sh" && . "$1/lib/patrol.sh" && . "$1/lib/gate.sh" && . "$2/poker/line.sh" && _lr_reader || exit 9
  landing_report "$3" "$PWD" yes "$4"' _ "$REPO/payload/scripts" "$BIONIC_HOOKS_DIR" "$(ll_plan "$1")" "${2:-}" 2>/dev/null ); }
pt_parts() { printf '%s\n' "$1" | awk -v r="$2" '$1 == r { for (i = 3; i <= NF; i++) if ($i ~ /^(minutes|queued|gate|suites|rework|held-by)=/) s = s " " $i; print substr(s, 2) }'; }
PT="$(ll_world)"
{ pt_l 00 'ev=ready|row=T1|commit=c1'; pt_l 01 'ev=ready|row=T4|commit=c4'
  pt_l 02 'ev=check|state=start|row=T1|commit=c1'; pt_l 02 'ev=candidate|row=T1|base=b0|commit=k1'
  pt_l 03 'ev=check|state=start|row=T4|commit=c4'; pt_l 03 'ev=candidate|row=T4|base=b0|commit=k4'
  pt_l 08 'ev=check|state=waiting|row=T4|on=held|req=-'
  pt_v 15 T1 k1 a.test.sh green 03 03; pt_l 16 'ev=published|row=T1|commit=k1|kind=queue|by=-|why=-'
  pt_l 16 'ev=check|state=stop|row=T1|commit=c1|why=published'
  pt_v 20 T4 k4 b.test.sh green 04 14; pt_l 21 'ev=published|row=T4|commit=k4|kind=queue|by=-|why=-'
  pt_l 21 'ev=check|state=stop|row=T4|commit=c4|why=published'
  pt_l 30 'ev=ready|row=T3|commit=c3'; pt_l 33 'ev=check|state=start|row=T3|commit=c3'
  pt_l 33 'ev=candidate|row=T3|base=b1|commit=k3'; pt_v 37 T3 k3 a.test.sh red 34 34
  pt_l 37 'ev=returned|row=T3|why=red|detail=-|log=-'; pt_l 37 'ev=check|state=stop|row=T3|commit=c3|why=returned'
  pt_l 42 'ev=ready|row=T3|commit=c3b'; pt_l 43 'ev=check|state=start|row=T3|commit=c3b'
  pt_l 43 'ev=candidate|row=T3|base=b2|commit=k3b'; pt_v 48 T3 k3b a.test.sh green 44 44
  pt_l 49 'ev=published|row=T3|commit=k3b|kind=queue|by=-|why=-'; pt_l 49 'ev=check|state=stop|row=T3|commit=c3b|why=published'
} >> "$(ll_log "$PT")"
seal_fixture "$(ll_plan "$PT")" "$(ll_log "$PT")"
PTR="$(pt_report "$PT")"
expect_eq "(pt1) each landing's four parts, the return's five minutes in rework alone" \
  "minutes=16.0 queued=2.0 gate=0.0 suites=14.0 rework=0.0|minutes=20.0 queued=2.0 gate=10.0 suites=8.0 rework=0.0|minutes=19.0 queued=4.0 gate=0.0 suites=10.0 rework=5.0" \
  "$(for r in T1 T4 T3; do pt_parts "$PTR" "$r" | sed 's/ held-by=[^ ]*//'; done | paste -sd'|' -)"
expect_eq "(pt1b) …and on every row the four sum to its minutes within 1.0" "T1 T4 T3" \
  "$(printf '%s\n' "$PTR" | awk '$2 == "queue" { s = 0; for (i = 3; i <= NF; i++) { split($i, kv, "=")
    if (kv[1] == "minutes") m = kv[2]; else if (kv[1] ~ /^(queued|gate|suites|rework)$/) s += kv[2] }
    d = s - m; if (d < 0) d = -d; if (d <= 1.0) o = o " " $1 } END { print substr(o, 2) }')"
expect_eq "(pt2) a second line prints each part's median and 75th percentile" \
  "parts: queued median=2.0m p75=3.0m · gate median=0.0m p75=5.0m · suites median=10.0m p75=12.0m · rework median=0.0m p75=2.5m" \
  "$(printf '%s\n' "$PTR" | sed -n 2p)"
expect_eq "(pg) the gate's ten minutes name T1's a, which held the room; the rows that never waited name none" \
  "held-by=T1/a.test.sh:10.0m|held-by=-|held-by=-" \
  "$(for r in T4 T1 T3; do pt_parts "$PTR" "$r" | sed 's/.* //'; done | paste -sd'|' -)"
# fails-when: a holder's run is read by splitting its suite's name on a hyphen (pgh), or held-by is settled when the held
# row lands, before a holder's verdict is written (pgl).
# T4 waits 4-14 for b while T1 runs <suite>, admitted at 3, its verdict at <mm>, published a minute later.
pt_hold() {  # <T1's suite> <T1's verdict mm> -> T4's held-by
  local w; w="$(ll_world)"
  { pt_l 00 'ev=ready|row=T1|commit=c1'; pt_l 01 'ev=ready|row=T4|commit=c4'
    pt_l 02 'ev=check|state=start|row=T1|commit=c1'; pt_l 02 'ev=candidate|row=T1|base=b0|commit=k1'
    pt_l 03 'ev=check|state=start|row=T4|commit=c4'; pt_l 03 'ev=candidate|row=T4|base=b0|commit=k4'
    if [ "$2" -lt 20 ]; then pt_v "$2" T1 k1 "$1" green 03 03; pt_l $(($2 + 1)) 'ev=published|row=T1|commit=k1|kind=queue|by=-|why=-'; fi
    pt_v 20 T4 k4 b.test.sh green 04 14; pt_l 21 'ev=published|row=T4|commit=k4|kind=queue|by=-|why=-'
    if [ "$2" -gt 21 ]; then pt_v "$2" T1 k1 "$1" green 03 03; pt_l $(($2 + 1)) 'ev=published|row=T1|commit=k1|kind=queue|by=-|why=-'; fi
  } >> "$(ll_log "$w")"
  seal_fixture "$(ll_plan "$w")" "$(ll_log "$w")"
  pt_parts "$(pt_report "$w")" T4 | sed 's/.* //'
}
expect_eq "(pgh) a holder whose suite's name holds a hyphen is named, beside (pg)'s plain name" \
  "held-by=T1/a.test.sh:10.0m|held-by=T1/a-b.test.sh:10.0m" "$(pt_hold a.test.sh 15)|$(pt_hold a-b.test.sh 15)"
expect_eq "(pgl) a holder whose verdict is written after the held row landed is named" \
  "held-by=T1/a.test.sh:10.0m" "$(pt_hold a.test.sh 25)"
# THE 2.7.0 SHAPE: T3 again, carried by a drainer; a batch stands for the check's start, no drainer is queued.
PO="$(ll_world)"
{ pt_l 29 'ev=drain|state=stop|why=idle'; pt_l 30 'ev=ready|row=T3|commit=c3'; pt_l 31 'ev=drain|state=start'
  pt_l 31 'ev=carry|row=T3|commit=c3'; pt_l 32 'ev=candidate|row=T3|base=b1|commit=k3'
  pt_l 33 'ev=batch|id=bA|rows=T3|base=b1|commit=k3|tree=-'; pt_v 37 T3 k3 a.test.sh red 34 34 batch=bA
  pt_l 37 'ev=returned|row=T3|why=red|detail=-|log=-'; pt_l 38 'ev=drain|state=stop|why=idle'
  pt_l 42 'ev=ready|row=T3|commit=c3b'; pt_l 42 'ev=drain|state=start'; pt_l 42 'ev=carry|row=T3|commit=c3b'
  pt_l 43 'ev=batch|id=bB|rows=T3|base=b2|commit=k3b|tree=-'; pt_v 48 T3 k3b a.test.sh green 44 44 batch=bB
  pt_l 49 'ev=published|row=T3|commit=k3b|kind=queue|by=-|why=-|batch=bB'; pt_l 49 'ev=drain|state=stop|why=idle'
} >> "$(ll_log "$PO")"
seal_fixture "$(ll_plan "$PO")" "$(ll_log "$PO")"
expect_eq "(pto) the same landing written by the 2.7.0 line gives the same four parts" \
  "minutes=19.0 queued=4.0 gate=0.0 suites=10.0 rework=5.0 held-by=-" "$(pt_parts "$(pt_report "$PO")" T3)"
pt_run() { pt_l "$1" "ev=run|log=r$1.log|rc=0" >> "$(ll_log "$PT")"; seal_fixture "$(ll_plan "$PT")" "$(ll_log "$PT")"
  pt_report "$PT" 2026-11-03T00:52:00Z | sed -n 's/.* run=\([0-9]*\) .*/\1/p'; }
expect_eq "(pti) a note at an instant counts the runs to it, the same once a later run is written" "1|1" "$(pt_run 50)|$(pt_run 55)"

section "§TEST-WAIT: each landed task's wait for room and for its writers' test runs, drawn from the run's log alone (AC-18.1)"
# fails-when: room is the run's ended less its asked (tw1 reads 480s for T1); the figure is read from the gate's request
# files, which are pruned after a day (tw2 reads the files' 900s); a run is credited by its agent's name read as the row
# (tw1: wx-T1 is T1's writer by its dispatch); a run untimed, or by no dispatched agent, counts (tw1, tw3).
# THE LOG: §PARTS's three landings. T1's writer wx-T1 runs twice: asked 05, admitted 07, ended 12 (room 120 s, run
# 300 s), then after its landing 17, 17, 18 (0 s, 60 s), and once untimed. T4's writer runs 02, 06, 10 (240 s, 240 s), then waits 11 to 12
# and is never admitted (60 s of room, no run). T3's writer runs nothing timed; stray, dispatched for no row, runs 20-30.
tw_run() {  # <at mm> <agent> <asked mm> <admitted mm or -> <ended mm>
  local d=""; [ "$4" = - ] || d="|admitted=$(pt_e "$4")"
  pt_l "$1" "ev=run|log=.bionic/tmp/runs/$2-a$1.log|head=-|dirty=0|rc=0|sha256=-|starter=orchestrator|agent=$2|asked=$(pt_e "$3")$d|ended=$(pt_e "$5")"
}
TW="$(ll_world)"
cat "$(ll_log "$PT")" > "$(ll_log "$TW")"
{ pt_l 00 'ev=dispatch|row=T1|name=wx-T1'; pt_l 00 'ev=dispatch|row=T4|name=T4'; pt_l 29 'ev=dispatch|row=T3|name=T3'
  tw_run 12 wx-T1 05 07 12; tw_run 18 wx-T1 17 17 18
  pt_l 14 'ev=run|log=.bionic/tmp/runs/wx-T1-b.test.sh.log|head=-|dirty=0|rc=0|sha256=-|starter=orchestrator|agent=wx-T1'
  tw_run 10 T4 02 06 10; tw_run 12 T4 11 - 12; tw_run 30 stray 20 22 30
} >> "$(ll_log "$TW")"
seal_fixture "$(ll_plan "$TW")" "$(ll_log "$TW")"
tw_wait() { printf '%s\n' "$1" | awk -v r="$2" '$1 == r { for (i = 3; i < NF; i++) if ($i == "test-wait") { print $(i + 1) " " $(i + 2); exit } }'; }
# The gate's own files for the same runs, each saying 900 s of room: a reader of them disagrees with the log.
mkdir -p "$BIONIC_GATE_DIR/requests"
for TWN in 9001 9002 9003; do
  printf 'key=a.test.sh\nkind=work\nwho=%s:wx-T1\ntree=%s\nasked=%s\nholder=-\nadmitted=%s\npromise=1:1:1\nended=%s\nrc=0\n' \
    "$WORLD_SID" "$TW" "$(pt_e 00)" "$(pt_e 15)" "$(pt_e 16)" > "$BIONIC_GATE_DIR/requests/$TWN"
done
TWR="$(pt_report "$TW")"
expect_nonempty "(tw0) precondition: the report prints T1's landing row" "$(printf '%s\n' "$TWR" | awk '$1 == "T1"')"
expect_eq "(tw1) each task's room and run are the sums of its writers' timed runs: admitted less asked, ended less admitted" \
  "room=120s run=360s|room=300s run=240s|room=- run=-" \
  "$(for r in T1 T4 T3; do tw_wait "$TWR" "$r"; done | paste -sd'|' -)"
expect_eq "(tw1b) …and the four parts and held-by are as §PARTS reads them" "$(pt_parts "$PTR" T4)" "$(pt_parts "$TWR" T4)"
rm -f "$BIONIC_GATE_DIR"/requests/900[123]
expect_eq "(tw2) with the gate's files gone the figures are unchanged" \
  "room=120s run=360s|room=300s run=240s" "$(for r in T1 T4; do tw_wait "$(pt_report "$TW")" "$r"; done | paste -sd'|' -)"
expect_eq "(tw3) a report at an instant counts the runs written by it: T1's second run is not yet" \
  "room=120s run=300s" "$(tw_wait "$(pt_report "$TW" 2026-11-03T00:17:00Z)" T1)"

section "§OVERRUN: a queued landing's overrun line is written at its publish, never for a red that did not land"
# The release check prints its overrun line and fails until a file outside the tree is made.
# fails-when: the line is written when the check has run, before its result is read, so a failed check writes one (ov1)
# and the re-land a second (ov2).
OV="$(ll_world)"
printf 'echo "overrun: tests 5/0 · within 10"; [ -e "$LL_SIG/ov.ok" ]\n' > "$OV/chk.sh"; printf 'release-check: bash chk.sh\n' >> "$OV/.bionic/config.yaml"
git -C "$OV" add chk.sh && git -C "$OV" commit -qm "a check inside its rule"
ll_verb "$OV" T1
expect_eq "(ov1) the check prints its overrun and fails: T1 is returned, unpublished, and no overrun line is written (ov2 reads one)" "1|0|0" \
  "$([ "$LL_RC" != 0 ] && echo 1)|$(ll_ev "$OV" published | grep -c '|row=T1|')|$(ll_ev "$OV" overrun | grep -c . || :)"
touch "$LL_SIG/ov.ok"
ll_verb "$OV" T1
expect_eq "(ov2) re-landed green it publishes with exactly one overrun line, its row's" "0|1|1" \
  "$LL_RC|$(ll_ev "$OV" overrun | grep -c . || :)|$(ll_ev "$OV" overrun | grep -c '|budget=tests|n=5|amount=0|row=T1|' || :)"

section "§LOG:ready writes its acts to the run's log, and no landing record; a part is no landing"
# fails-when: §READY leaves no ready of T1 in the run's log or a second file of events beside it; a row-less part reads as a landing.
expect_eq "(lg1) the run's log holds T1's ready event, and no file of the record holds event lines: the log is in the home" "T1|" \
  "$(awk -F'|' '$1 == "run/v1" && $2 == "ev=ready" { print substr($3, 5); exit }' "$(ll_log "$RR")" 2>/dev/null)|$(cd "$RR/.bionic/docs/record/wave-x" 2>/dev/null && /usr/bin/grep -lE '^(line|owed|run)/v1[|]' -- * 2>/dev/null | paste -sd' ' -)"
TW="$(ll_world)"; TWP="$(ll_plan "$TW")"; TWL="$(ll_log "$TW")"; TWA="$(run_address "$TWP")"; TWC=0123456789abcdef0123456789abcdef01234567
tw_lib() { ( . "$REPO/payload/scripts/lib/roots.sh" >/dev/null 2>&1; . "$REPO/payload/scripts/lib/proof.sh" >/dev/null 2>&1 \
  && . "$REPO/payload/scripts/lib/units.sh" >/dev/null 2>&1 && "$@" ) 2>/dev/null; }
printf 'run/v1|ev=published|row=T3|commit=c3|kind=queue|by=-|why=-|at=2026-11-03T00:00:03Z\n' >> "$TWL"
printf 'run/v1|ev=published|part=reviews|commit=%s|branch=wave/x|tree=-|by=T3|at=2026-11-03T00:00:05Z\n' "$TWC" >> "$TWL"
seal_fixture "$TWP" "$TWL"
expect_eq "(lg3) a part is no landing: the record's landings and the reader's landed rows are T3 alone, the part in the log" "T3|T3|1" \
  "$(tw_lib units_record_landings "$TWA" | cut -f2 | paste -sd' ' -)|$(bash "$REPO/payload/scripts/reader.sh" "$TWP" landed | sed -n 's/.*|row=\([^|]*\)|.*/\1/p' | paste -sd' ' -)|$(grep -c '|part=reviews|' "$TWL")"

# fails-when: a reader handed the copy's path, a log no plan joins, answers it as a log with no lines, or refuses it without
# naming the path; a caller of units_record_landings reads its refusal as no landings.
tw_say() {  # <function> <args…> -> `<stdout>|rc=<exit>|<stderr>` of it under tw_lib's libraries
  local o rc
  o="$( ( . "$REPO/payload/scripts/lib/roots.sh" >/dev/null 2>&1; . "$REPO/payload/scripts/lib/proof.sh" >/dev/null 2>&1 \
    && . "$REPO/payload/scripts/lib/units.sh" >/dev/null 2>&1 && . "$REPO/payload/scripts/lib/reader.sh" >/dev/null 2>&1 && "$@" ) 2>"$WORLD_ROOT/tw.err" )"; rc=$?
  printf '%s|rc=%s|%s' "$o" "$rc" "$(cat "$WORLD_ROOT/tw.err")"
}
TWW="reader: $TWL joins to no plan, so it is not read: a run's log is named by its address, <docs>/record/<run>/run.log"
expect_eq "(lg4-0) precondition: the log stands in the home, so its copy's path and its address are two names" "home|address" \
  "$(case "$TWL" in (*/.git/bionic-seal/*) printf home ;; esac)|$(case "$TWA" in ("$TW"/.bionic/docs/record/wave-x/run.log) printf address ;; esac)"
expect_eq "(lg4) the filtered reader handed the copy's path exits 2 and names it, beside (lg3)'s answer at the address" "|rc=2|$TWW" \
  "$(tw_say reader_filter "$TWL" published state '{ print }')"
expect_eq "(lg4b) …and so does the kept reader" "|rc=2|$TWW" "$(tw_say reader_kept_read "$TWL" state '{ print }')"
expect_eq "(lg4c) units_record_landings handed the copy's path exits 2 with the reader's words, where the address reads T3 in (lg3)" "|rc=2|$TWW" \
  "$(tw_say units_record_landings "$TWL")"
expect_eq "(lg4d) the release reader takes that 2 as a refusal, not as no release row landed" "|rc=2|$TWW" \
  "$(tw_say _line_release_landed "$TWP" "$TWL")"

section "§NO-DEBT-LINE: a landing over a log holding an older run's debt lines prints no burned-and-touched line"
# fails-when: the landing report's debt line is kept, so `debt: burned N, touched M` follows LANDED.
ND="$(ll_rworld)"
printf 'run/v1|ev=debt|concept=widget_parse|kind=duplicate|sites=a.sh:1|raised-by=record/x.md|touches=2|at=2026-10-04T00:00:30Z\n' >> "$(ll_log "$ND")"
seal_fixture "$(ll_plan "$ND")" "$(ll_log "$ND")"
ll_verb "$ND" T1
expect_eq "(nd1) the row lands and its report holds no debt line, the growth line next after LANDED" "0|LANDED T1|0|rows: " \
  "$LL_RC|$(printf '%s\n' "$LL_OUT" | grep '^LANDED ' | cut -d' ' -f1-2)|$(printf '%s\n' "$LL_OUT" | /usr/bin/grep -c '^debt: ' || true)|$(printf '%s\n' "$LL_OUT" | awk '/^LANDED / { on = 1; next } on { print substr($0, 1, 6); exit }')"

finish
