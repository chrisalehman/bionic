#!/bin/bash
# Tests for `hooks/session-poker.sh sitrep` — the situation report's fact sheet: one `<key>: <value>` fact per line in a fixed
# order, every clock time local and 12-hour; `--line` is the Patrol's status.
#
#   §SHEET
#   §CLOCK-WORK
#   §PACE-CLOSE
#   §RELEASE-WAITS
#   §CLOSE-RUNNING
#   §CLOSE-KIND
#   §CLOSE-UPSTREAM
#   §WASTE
#   §ONE-PARSER
#   §SPAN
#   §WAITING
#   §WAITS
#   §PR-WAIT
#   §KINDS
#   §CLOCK
#   §GONE
#   §ORDER
#   §METRICS
#   §WHOLE
#   §FORECAST
#   §PACE
#   §CLOSE-CASES
#   §LINE
#   §UNBOUND
#   §ARGS
#   §SURFACES
#   §REST
# Hermetic: one repository per world under a temp root (a 17-task plan at version 15, its run's log, a gate store of its own);
# the clock is BIONIC_NOW_EPOCH and the zone is pinned; the machine's probes are pinned as the session-poker prelude pins them,
# because the gate's scan samples them.
# Fixture fidelity: synthesized in the shapes the writers write (the run's log events, the asks as lib/owed.sh opens and closes
# them, the proofs as lib/proof.sh writes them, the gate's request files, a session's binding through the bind verb); the sections
# that test an older run's homes still write those homes.
# Red evidence against a mutated copy: SITREP_POKER_UNDER_TEST=/path/to/mutant.sh bash tests/sitrep.test.sh
# Usage: bash tests/sitrep.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"

POKER="${SITREP_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
. "$(dirname "$0")/sitrep.prelude.sh"

section "§SHEET: the sheet over a run holding every fact kind — each fact appears as its key, in the sheet's order"
# fails-when: a fact of the fixture is missing from the sheet. The field reader every later section reads through is
expect_eq "F0 a task line's five fields, the description and the note holding spaces" \
  "T7|4|failed|Row 7 body|red at head" \
  "$(for f in id step state desc note; do sr_f 'task: id=T7 step=4 state=failed desc=Row 7 body note=red at head' "$f"; done | sr_join)"
expect_eq "F0b an ask line's six fields, the last holding spaces" "approve:release|T12 and T17|approval: release|1:00 PM|no|event review adversarial re-run" \
  "$(for f in key holds title raised blocks waits; do sr_f 'ask: key=approve:release holds=T12 and T17 title=approval: release raised=1:00 PM blocks=no waits=event review adversarial re-run' "$f"; done | sr_join)"
sr_sheet_world sheet
sr_run "$SR_PLAN"
SR_SHEET="$OUT"
expect_eq "SH0 sitrep <plan> exits 0 with nothing on stderr" "0|" "$RC|$ERR"
expect_eq "SH1 the first line says the sheet is the model's input, never the user's" "$SR_HEAD" "$(printf '%s\n' "$OUT" | head -1)"
expect_eq "SH2 every other line is one fact, <key>: <value>, and there are dozens of them" "0|yes" \
  "$(printf '%s\n' "$OUT" | tail -n +2 | /usr/bin/grep -cvE '^[a-z][a-z.-]*: [^ ]')|$([ "$(printf '%s\n' "$OUT" | tail -n +2 | /usr/bin/grep -cE '^[a-z][a-z.-]*: [^ ]')" -ge 40 ] && echo yes)"
expect_eq "SH3 the keys, in the sheet's order, each kind's lines together" "$SR_ORDER" "$(sr_keys)"
expect_eq "SH4 the run: release, name, wave, now, step, project, its start and its last landing" \
  "9.9.0|wave-02-fx|2|Tuesday 3:00 PM|4|sheet|3:00 AM|T4 at 5:12 AM" \
  "$(for k in run.release run.name run.wave run.now run.step run.project run.started run.last-landing; do sr_val "$k"; done | sr_join)"
expect_eq "SH5 ten steps, each with its number, name, state and task count: 0 to 3 done, 4 running with its 16 tasks, 5 to 9 pending" \
  "0 Configure done 0|3 Plan done 0|4 Implement running 16|5 Verify pending 0|9 Close-out pending 0|10" \
  "$(sr_lines step | while IFS= read -r l; do printf '%s %s %s %s\n' "$(sr_f "$l" n)" "$(sr_f "$l" name)" "$(sr_f "$l" state)" "$(sr_f "$l" tasks)"; done | awk 'NR == 1 || NR == 4 || NR == 5 || NR == 6 || NR == 10' | sr_join)|$(sr_lines step | /usr/bin/grep -c .)"
expect_eq "SH6 one task line per task not dropped: sixteen, T16 among none of them while T15 is there" "16|0|1" \
  "$(sr_lines task | /usr/bin/grep -c .)|$(sr_lines task | /usr/bin/grep -c '^task: id=T16 ')|$(sr_lines task | /usr/bin/grep -c '^task: id=T15 ')"
expect_eq "SH7 each task's step, state and few words: done with its landing time, failed red, held, a review in flight, waiting" \
  "4|done|landed 3:06 AM|failed|red|pending|-|held|waits on your approval of the release|running|pending|waits on 4/8|pending|-" \
  "$(sr_f "$(sr_task T1)" step)|$(sr_f "$(sr_task T1)" state)|$(sr_f "$(sr_task T1)" note)|$(sr_f "$(sr_task T7)" state)|$(sr_f "$(sr_task T7)" note)|$(sr_f "$(sr_task T11)" state)|$(sr_f "$(sr_task T11)" note)|$(sr_f "$(sr_task T12)" state)|$(sr_f "$(sr_task T12)" note)|$(sr_f "$(sr_task T13)" state)|$(sr_f "$(sr_task T9)" state)|$(sr_f "$(sr_task T9)" note)|$(sr_f "$(sr_task T10)" state)|$(sr_f "$(sr_task T10)" note)"
expect_eq "SH8 each task's title, the plan card's: the cell up to its first '. ', else up to its first ' · '" \
  "Row one the thing (D1; AC-1.1)|Haiku 5.5 at high (REQ-8; AC-8.1)|Third row|The long one (D8)" \
  "$(for t in T1 T2 T3 T8; do sr_f "$(sr_task "$t")" desc; done | sr_join)"
expect_eq "SH9 the measurements in numbers: landed, pace, correctness and waste; no metric line" \
  "4 tasks, 120 of 570 min, 21%|25%|21%|1: 0 green, 1 red|red at aaaaaaaa, not in this head's history|1 passed, 1 failed, 1 running|1|1 task, 30 min|1 of 6|72 min|0" \
  "$(for k in work.landed pace.time-used pace.work-landed tests.suites-run tests.whole-run reviews findings.open waste.dropped waste.runs-discarded waste.ready-unstarted; do sr_m "$k"; done | sr_join)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^metric\.')"
expect_eq "SH10 each goal's name and status, in the plan's order" "fast landings=met|tests=not met|handoff=not measured" \
  "$(sr_lines goal | while IFS= read -r l; do printf '%s=%s\n' "$(sr_f "$l" name)" "$(sr_f "$l" status)"; done | sr_join)"
expect_eq "SH10b …each with what measures it and what it read" "yes|yes" \
  "$(sr_f "$(sr_lines goal | /usr/bin/grep 'name=tests ')" measure | /usr/bin/grep -q '^whole run under 45 min at the approved head — the whole run took 50 min' && echo yes)|$(sr_f "$(sr_lines goal | /usr/bin/grep 'name=fast landings ')" measure | /usr/bin/grep -q 'median is 9 min' && echo yes)"
expect_eq "SH11 the close: the chain from now at 1× with no launch on record, its basis in words, the forecast end" \
  "5:30 PM|yes|48 h, ends 3:00 AM 2026-10-08" \
  "$(sr_m close.predicted)|$(sr_d close.predicted | /usr/bin/grep -q 'basis: .*build tasks at 1×: 0 landed build tasks have a launch and a landing on record, under 3' && echo yes)|$(sr_m clock.forecast)"
expect_eq "SH12 every ask open on the register is one ask line, the decision put on the ledger among them; the closed one is not" \
  "approve:release|waive:adversarial|row:AC-1.2|ruling:r1|gate:abc|decide:D21|0" \
  "$(sr_lines ask | while IFS= read -r l; do sr_f "$l" key; done | sr_join)|$(sr_lines ask | /usr/bin/grep -c 'key=approve:merge ')"
expect_eq "SH13 an ask's line: what it holds, its title and when it was raised, on the local clock" \
  "4/12|approval: release|1:00 PM|nothing|D21 · the gate the judge holds|1:30 PM" \
  "$(for k in approve:release decide:D21; do for f in holds title raised; do sr_f "$(sr_ask "$k")" "$f"; done; done | sr_join)"
# blocks=yes only when the ask holds a task, the release or the merge AND waits on the user; waits= is `user` or `event <what>`
# and stands last. The card places the ask from them and the model never decides either.
# fails-when: an ask that holds nothing reads blocks=yes (it would sit under Blocked on you), a held one that waits on the
# user reads blocks=no, or an ask line carries no waits= field.
expect_eq "SH13b an ask holding a task reads blocks=yes, one holding nothing blocks=no, both waiting on the user" "yes|user|no|user" \
  "$(sr_f "$(sr_ask approve:release)" blocks)|$(sr_f "$(sr_ask approve:release)" waits)|$(sr_f "$(sr_ask decide:D21)" blocks)|$(sr_f "$(sr_ask decide:D21)" waits)"
expect_eq "SH13c every ask line's blocks= is yes exactly when its holds= is not nothing and its waits= is user, and both values occur on this sheet (SH13b read the two)" "0|yes|yes" \
  "$(sr_lines ask | while IFS= read -r l; do h="$(sr_f "$l" holds)"; b="$(sr_f "$l" blocks)"; w="$(sr_f "$l" waits)"; if [ "$h" != nothing ] && [ "$w" = user ]; then [ "$b" = yes ] || echo bad; else [ "$b" = no ] || echo bad; fi; done | /usr/bin/grep -c bad)|$(sr_lines ask | /usr/bin/grep -q ' blocks=yes waits=' && echo yes)|$(sr_lines ask | /usr/bin/grep -q ' blocks=no waits=' && echo yes)"
expect_eq "SH13d every ask line ends in its waits= field, user or event <what> (the field reader returned a value for each, SH13b read two)" "0|6" \
  "$(sr_lines ask | while IFS= read -r l; do w="$(sr_f "$l" waits)"; [ "$w" = user ] || [ "${w#event ?}" != "$w" ] || echo bad; done | /usr/bin/grep -c bad)|$(sr_lines ask | /usr/bin/grep -c ' waits=')"
expect_eq "SH14 every review: its question, scope, result, time, open findings and record; the review in flight with them" \
  "evidence whole fail 1:00 PM 1 record/wave-02-fx/auditor-evidence.md|adversarial piece pass 1:05 PM 0 record/wave-02-fx/critic-adversarial.md|T13 whole running - 0 -" \
  "$(sr_lines review | while IFS= read -r l; do printf '%s %s %s %s %s %s\n' "$(sr_f "$l" question)" "$(sr_f "$l" scope)" "$(sr_f "$l" result)" "$(sr_f "$l" at)" "$(sr_f "$l" open-findings)" "$(sr_f "$l" record)"; done | sr_join)"

section "§CLOCK-WORK: the clock and the work, each line a measurement naming what it measures, its unit and its source"
# Approved at 3:00 AM, now 3:00 PM, a 48 h forecast. T17 was planned (task-add before the approval), T18 added after it, T16 dropped;
# rosters launch T1 to T4 30, 30, 60 and 60 min before their landings, T5 and T6 at 12:00Z, T7 and T8 at 20:00Z, all four running.
# fails-when: a line is missing, holds a number the record does not give, or carries no measure, unit and source.
sr_mw_world() {
  SR_EXTRA=1 sr_world "$1" "6 6 12 12"
  sr_ev "ev=drop|row=T16|why=fixture|at=2026-10-06T13:00:00Z"
  sr_ev "ev=born|row=T17|at=2026-10-06T09:00:00Z"; sr_ev "ev=born|row=T18|at=2026-10-06T12:00:00Z"
  sr_launch T1 09:36:00; sr_launch T2 10:06:00; sr_launch T3 10:12:00; sr_launch T4 11:12:00
  sr_launch T5 12:00:00; sr_launch T6 12:00:00; sr_launch T7 20:00:00; sr_launch T8 20:00:00
}
SR_MEASURED="clock.now clock.approved clock.forecast clock.elapsed clock.elapsed-share work.planned work.added work.dropped work.landed work.left work.width work.task-time pace.time-used pace.work-landed close.chain close.predicted close.unscaled close.waits-on-you tests.suites-run tests.suites-total tests.whole-run reviews findings.open waste.dropped waste.runs-discarded waste.ready-unstarted waste.waiting-on-you"
sr_mw_world clock-work
sr_run "$SR_PLAN"
expect_eq "MW0 precondition: the world prints (rc 0) and the extractor reads a measurement and its words" "0|3:00 PM|yes" \
  "$RC|$(sr_m clock.now)|$([ -n "$(sr_d clock.now)" ] && echo yes)"
expect_eq "MW1 the clock: now, the approval, the forecast and its end, the time since the approval and its share of the forecast" \
  "3:00 PM|3:00 AM|48 h, ends 3:00 AM 2026-10-08|12 h|25%" \
  "$(for k in clock.now clock.approved clock.forecast clock.elapsed clock.elapsed-share; do sr_m "$k"; done | sr_join)"
expect_eq "MW2 the work: planned at the approval (T17 added before it), added after it (T18), dropped, landed, left" \
  "17 tasks, 600 min|1 task, 30 min|1 task, 30 min|4 tasks, 120 of 600 min, 20%|13 tasks, 480 min" \
  "$(for k in work.planned work.added work.dropped work.landed work.left; do sr_m "$k"; done | sr_join)"
expect_eq "MW3 the width from the launches to the landings (or now): two at once for most of the minutes a task ran, four at the peak" \
  "median 2, peak 4" "$(sr_m work.width)"
expect_eq "MW4 the landed tasks' own time, launch to landing, against their sizes" "4 tasks, 180 min against 120 sized min" "$(sr_m work.task-time)"
sr_unlabelled() {
  local k d
  for k in $SR_MEASURED; do
    d="$(sr_d "$k")"
    case "$d" in ?*' · unit: '*' · source: '?*|?*' · unit: '*' · basis: '?*) ;; *) printf '%s ' "$k" ;; esac
  done
}
expect_eq "MW5 every measured line names what it measures, its unit and its source (or basis)" "" "$(sr_unlabelled)"
expect_eq "MW6 the old metric lines are gone, while the measurements stand in their place" "0|27" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^metric\.')|$(for k in $SR_MEASURED; do sr_lines "$k"; done | /usr/bin/grep -c .)"
expect_eq "MW6b …no line holds the old pace ratio or the plan's allowance" "0|0" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '×,')|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'the plan allowed')"
SR_APPROVED=none sr_world clock-unapproved "6 6 12 12"
sr_run "$SR_PLAN"
expect_eq "MW7 no approval: the clock says so, and every task is planned" "3:00 PM|-|-|-|17 tasks, 600 min|0 tasks, 0 min" \
  "$(for k in clock.now clock.approved clock.elapsed clock.elapsed-share work.planned work.added; do sr_m "$k"; done | sr_join)"

section "§PACE-CLOSE: pace is work landed against forecast time used; the close is the chain from now, scaled by the landed tasks' own time over their size once three have landed"
# fails-when: pace compares unlike units, the close is scaled by a span from the approval, or by fewer than three tasks.
sr_mw_world pace-close
sr_run "$SR_PLAN"
expect_eq "PC1 pace: the forecast time used and the work landed, both shares" "25%|20%" "$(sr_m pace.time-used)|$(sr_m pace.work-landed)"
expect_eq "PC2 the chain left, by label, and its sized minutes" "4/8 → 4/9, 150 min" "$(sr_m close.chain)"
expect_eq "PC3 the close: T8, 120 min in, has its 15 min cadence left, then T9 at 60 × 180 over 120 = 90; the same unscaled, 15 then 60" "4:45 PM|4:15 PM" \
  "$(sr_m close.predicted)|$(sr_m close.unscaled)"
expect_eq "PC3b …its basis in words names the landed tasks' own time and their size" "yes" \
  "$(sr_d close.predicted | /usr/bin/grep -q 'basis: .*4 landed build tasks.* 180 min .* 120 sized min' && echo yes)"
sr_run --line "$SR_PLAN"
expect_eq "PC4 the Patrol's status carries the predicted close" "close 4:45 PM" "${OUT##* · }"
awk '!/\|row=T4$/' "$SR_REPO/.bionic/tmp/roster-$SID.state" > "$SR_REPO/.bionic/tmp/r.t" && mv "$SR_REPO/.bionic/tmp/r.t" "$SR_REPO/.bionic/tmp/roster-$SID.state"
sr_run "$SR_PLAN"
expect_eq "PC5 three landed tasks with a launch scale the chain: T9 at 60 × 120 over 90 = 80 after T8's 15; the one with none is said" \
  "3 tasks, 120 min against 90 sized min; 1 landed task with no launch or landing on record|4:35 PM" "$(sr_m work.task-time)|$(sr_m close.predicted)"
awk '!/\|row=T3$/' "$SR_REPO/.bionic/tmp/roster-$SID.state" > "$SR_REPO/.bionic/tmp/r.t" && mv "$SR_REPO/.bionic/tmp/r.t" "$SR_REPO/.bionic/tmp/roster-$SID.state"
sr_run "$SR_PLAN"
expect_eq "PC6 two: the chain at 1×, the predicted close the unscaled one, and the basis says under 3" "4:15 PM|4:15 PM|yes" \
  "$(sr_m close.predicted)|$(sr_m close.unscaled)|$(sr_d close.predicted | /usr/bin/grep -q 'basis: .*at 1×.*under 3' && echo yes)"
sr_mw_world pace-waits
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z"
sr_run "$SR_PLAN"
expect_eq "PC7 an ask holding 4/12, off the chain: the prediction waits on no answer" "no" "$(sr_m close.waits-on-you)"
sr_set T9 deps "T8, approval:design"
sr_ask_ev "key=approve:design|sent=-|title=approval: design|at=2026-10-06T20:00:00Z"
sr_run "$SR_PLAN"
expect_eq "PC8 an ask holding 4/9, on the chain: the prediction assumes it is answered now, and names it" "yes: approve:design" \
  "$(sr_m close.waits-on-you)"

section "§RELEASE-WAITS: an ask that holds the release, so the close waits on you (AC-20.2)"
sr_mw_world release-waits
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z"
sr_run "$SR_PLAN"
expect_eq "SW0 precondition: an ask off the chain leaves the close waiting on no answer" "no" "$(sr_m close.waits-on-you)"
printf 'release-approval/v1|dec=1|key=decide:D9|at=2026-10-06T20:01:00Z\n' > "$SR_DIR/release-approval-0a1b2c3d4e5f.md"
sr_ask_ev "key=decide:D9|sent=-|title=decision: D9|at=2026-10-06T20:01:00Z"
sr_run "$SR_PLAN"
expect_eq "SW1 the decision the release page puts is on the sheet holding the release" "the release" "$(sr_f "$(sr_ask decide:D9)" holds)"
expect_eq "SW2 …and the close waits on you, naming it" "yes: decide:D9" "$(sr_m close.waits-on-you)"

# The close counts what is running and scales by kind. T1 to T4 landed, each 100 sized min and launched 6 min before its landing:
# 24 min over 400 sized min, a ratio of 0.06 that any build row left pending is scaled by; every row past T4 writes only its
# record. Now is 3:00 PM.
sr_close_world() {
  local i
  sr_world "$1" "5 5 5 5"
  for i in 1 2 3 4; do sr_set "T$i" size 100; done
  sr_launch T1 09:59:00; sr_launch T2 10:29:00; sr_launch T3 10:59:00; sr_launch T4 11:59:00
  for i in 5 6 7 8 9 10 11 12 13 14 15 16 17; do sr_set "T$i" status landed; sr_set "T$i" files ".bionic/docs/record/wave-02-fx/T$i.md"; done
}

section "§CLOSE-RUNNING: the predicted close counts a running row off the chain at its size less its elapsed, floored at its cadence"
# fails-when: a sheet with a running 90-minute row five minutes in, off the chain, predicts a close before that row's
# remaining time, a running row past its size counts nothing, or the roster's cadence is not the floor.
sr_close_world close-running
sr_open T5 verify 90 active
sr_open T6 build 30 pending; sr_open T7 build 30 pending T6
sr_launch T5 21:55:00
sr_run "$SR_PLAN"
expect_eq "CR0 precondition: the build ratio is in force, 24 min over 400 sized min" \
  "4 tasks, 24 min against 400 sized min" "$(sr_m work.task-time | sed 's/;.*$//')"
expect_eq "CR1 a verify row of 90 min five minutes in, off the chain: the close is 85 min out, the row's remaining, not the chain's" \
  "4:25 PM" "$(sr_m close.predicted)"
expect_eq "CR1b …the basis says a running task counts at its size less its elapsed" "yes" \
  "$(sr_d close.predicted | /usr/bin/grep -q 'basis: .*a running task at its size less its elapsed' && echo yes)"
sr_set T5 status landed
sr_run "$SR_PLAN"
expect_eq "CR2 control: the same row landed, the close follows the chain: T6 then T7 at 2 min each" "3:04 PM" "$(sr_m close.predicted)"
sr_close_world close-running-late
sr_open T5 verify 90 active
sr_open T6 build 30 pending; sr_open T7 build 30 pending T6
sr_launch T5 20:00:00
sr_run "$SR_PLAN"
expect_eq "CR3 a running row past its size has a cadence left, 15 min when its roster row names none" "3:15 PM" "$(sr_m close.predicted)"
sr_close_world close-running-cad
sr_open T5 verify 90 active
sr_open T6 build 30 pending; sr_open T7 build 30 pending T6
printf 'roster-state/v1|status=intended|session=%s|name=w-T5|agent_id=|launched_at=2026-10-06T20:00:00Z|plan=%s|row=T5|cadence=30 min\n' \
  "$SID" "$SR_PLAN" >> "$SR_REPO/.bionic/tmp/roster-$SID.state"
sr_run "$SR_PLAN"
expect_eq "CR4 …and the cadence its roster row holds when it names one: 30 min" "3:30 PM" "$(sr_m close.predicted)"

section "§CLOSE-KIND: a build row is scaled by the landed build rows' ratio; every other kind sits at face value; a row held on you is unscaled and named"
# fails-when: a 45-minute review row is scaled by a build ratio, a held row is scaled or not named, or a landed review's
# own time enters the build ratio.
sr_close_world close-kind
sr_open T5 review 45 pending
sr_run "$SR_PLAN"
expect_eq "KD0 precondition: the ratio is in force, 24 min over 400 sized min" "4 tasks, 24 min against 400 sized min" "$(sr_m work.task-time | sed 's/;.*$//')"
expect_eq "KD1 a 45-minute review row is at face value under a build ratio of 0.06: 45 min out" "3:45 PM" "$(sr_m close.predicted)"
sr_set T5 kind build
sr_run "$SR_PLAN"
expect_eq "KD1b control: the same 45 minutes as a build row are scaled, 3 min out" "3:03 PM" "$(sr_m close.predicted)"
KD2=""
for sr_k in build verify doc integrate close; do
  sr_open T5 "$sr_k" 20 pending
  sr_run "$SR_PLAN"
  KD2="$KD2$sr_k $(sr_m close.predicted)|"
done
expect_eq "KD2 by kind: a 20-minute build row is scaled to 1 min; verify, doc, integrate and close rows sit at their 20" \
  "build 3:01 PM|verify 3:20 PM|doc 3:20 PM|integrate 3:20 PM|close 3:20 PM|" "$KD2"
sr_open T5 build 90 pending approval:design
sr_ask_ev "key=approve:design|sent=-|title=approval: design|at=2026-10-06T20:00:00Z"
sr_run "$SR_PLAN"
expect_eq "KD3 a build row held on an ask open on you is unscaled, 90 min out, and the ask is named" "4:30 PM|yes: approve:design" \
  "$(sr_m close.predicted)|$(sr_m close.waits-on-you)"
sr_close_ask approve:design
sr_run "$SR_PLAN"
expect_eq "KD3b control: the ask answered, the same row is scaled to 5 min and nothing is waited on" "3:05 PM|no" \
  "$(sr_m close.predicted)|$(sr_m close.waits-on-you)"
sr_close_world close-kind-own
sr_set T4 kind review
awk '!/\|row=T4$/' "$SR_REPO/.bionic/tmp/roster-$SID.state" > "$SR_REPO/.bionic/tmp/r.t" && mv "$SR_REPO/.bionic/tmp/r.t" "$SR_REPO/.bionic/tmp/roster-$SID.state"
sr_launch T4 10:25:00
sr_open T5 build 45 pending
sr_run "$SR_PLAN"
expect_eq "KD4 a landed review's own time, 100 min, is no build row's: three landed build rows set the ratio, 18 over 300" \
  "3:03 PM|yes" "$(sr_m close.predicted)|$(sr_d close.predicted | /usr/bin/grep -q 'scaled by the 3 landed build tasks. own time over their size, 18 min over 300 sized min' && echo yes)"

section "§CLOSE-UPSTREAM: a verify row counts as upstream of the integrate row whether or not a read names it"
# fails-when: an open verify row is absent from the chain the integrate row heads, a landed one is on it, or the added
# edge joins two rows that already wait on each other the other way round.
sr_close_world close-upstream
awk '{ print } /^canonical_sdlc_version: 15$/ { print "regression: no" }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_open T5 verify 60 pending
sr_open T9 integrate 30 pending
sr_open T6 build 20 pending
sr_run "$SR_PLAN"
expect_eq "UP1 no read joins the verify row to the integrate row: the chain still runs 4/5 then 4/9, and the close is 90 min out" \
  "4/5 → 4/9, 90 min|4:30 PM" "$(sr_m close.chain)|$(sr_m close.predicted)"
sr_set T5 status landed
sr_run "$SR_PLAN"
expect_eq "UP2 control: the verify row landed, it is off the chain, which is the integrate row alone" "4/9, 30 min" "$(sr_m close.chain)"
sr_open T5 verify 60 active
sr_launch T5 21:55:00
sr_run "$SR_PLAN"
expect_eq "UP3 a running verify row is on the chain the integrate row heads" "4/5 → 4/9, 90 min" "$(sr_m close.chain)"
sr_open T5 verify 60 pending T9
sr_run "$SR_PLAN"
expect_eq "UP4 a verify row that reads what the integrate row writes keeps that order: no cycle, the chain 4/9 then 4/5" \
  "0|4/9 → 4/5, 90 min" "$RC|$(sr_m close.chain)"

section "§WASTE: correctness and waste as measurements; the minutes a task waited on you, overlaps counted once"
# fails-when: a count is not the record's, a closed ask's minutes are lost, an overlap counts twice, or a decision with
# no opened time is not read from its rounds.
sr_mw_world waste
mkdir -p "$SR_REPO/tests"; : > "$SR_REPO/tests/a.test.sh"; : > "$SR_REPO/tests/b.test.sh"
sr_run "$SR_PLAN"
expect_eq "WS1 correctness: the suites run by their last verdict, the suites the project has, the whole run, the reviews, the open findings" \
  "1: 1 green, 0 red|2|not run yet|0 passed, 0 failed, 0 running|0" \
  "$(for k in tests.suites-run tests.suites-total tests.whole-run reviews findings.open; do sr_m "$k"; done | sr_join)"
expect_eq "WS2 waste: dropped, suite runs discarded, ready tasks unstarted, minutes waiting on you" "1 task, 30 min|0 of 4|0 min|0 min" \
  "$(for k in waste.dropped waste.runs-discarded waste.ready-unstarted waste.waiting-on-you; do sr_m "$k"; done | sr_join)"
sr_set T9 deps "T8, approval:design"
sr_ask_ev "key=approve:design|sent=-|title=approval: design|at=2026-10-06T13:00:00Z"; sr_ask_ev "key=approve:design|reply=approve|at=2026-10-06T14:00:00Z"
sr_ask_ev "key=approve:other|sent=-|title=approval: other|at=2026-10-06T10:00:00Z"; sr_ask_ev "key=approve:other|reply=approve|at=2026-10-06T11:00:00Z"
sr_run "$SR_PLAN"
expect_eq "WS3 a closed ask that held a task counts from opened to closed; one that held nothing counts no minute" \
  "60 min: approve:design" "$(sr_m waste.waiting-on-you)"
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T13:30:00Z"
sr_run "$SR_PLAN"
expect_eq "WS4 an open ask counts from its raising to now, an overlap once" "540 min: approve:design and approve:release" \
  "$(sr_m waste.waiting-on-you)"
sr_mw_world waste-ledger
sr_set T10 deps approval:D5
sr_ledger_put D5 "the thing" "$SR_D_WAIT"; sr_ev "ev=decision|entry=Δ1|d=D5|verb=put|by=orchestrator|title=the thing again|wait=$SR_D_WAIT|at=2026-10-06T20:45:00Z"
sr_ev "ev=decision|entry=Δ2|d=D5|verb=ruled|said=1|by=fixture|title=the thing|at=2026-10-06T21:00:00Z"
sr_ask_ev "key=decide:D5|reply=ruled|at=2026-10-06T21:00:00Z"
sr_run "$SR_PLAN"
expect_eq "WS5 a decision with no opened time: from its first put to its close" "30 min: decide:D5" "$(sr_m waste.waiting-on-you)"
sr_unask decide:D5; sr_run "$SR_PLAN"
expect_eq "WS6 …and with no ask of it in the log, to the ruling's own time" "30 min: decide:D5" "$(sr_m waste.waiting-on-you)"

section "§ONE-PARSER: one rule for what rules a decision, settled among its verbs, and no reader of a ledger heading"
# fails-when: a decision whose only ruling of D<n> is a `settled` round is open to one reader and ruled to the other,
# or the sheet parses a ledger heading itself.
sr_world one-parser "6 6 12 12"
sr_set T10 deps approval:D5
sr_bind
sr_ledger_put D5 "the thing" "$SR_D_WAIT"; sr_ev "ev=decision|entry=Δ1|d=D5|verb=settled|said=1|by=fixture|title=the thing|at=2026-10-06T21:00:00Z"
sr_ask_ev "key=decide:D5|reply=ruled|at=2026-10-06T21:00:00Z"
sr_run "$SR_PLAN"
expect_eq "OP1 a decision whose only ruling is a settled round is ruled to the register's reader: the decisions verb prints it" \
  'D5 · settled "1" · fixture 2026-10-06 · the thing' "$(sr_poke decisions 2>&1)"
expect_eq "OP1b …and to the clock reader: from its put to the ruling's own clock, 30 minutes" "30 min: decide:D5" "$(sr_m waste.waiting-on-you)"
expect_eq "OP1c …and open to neither: the sheet owes no ask for it" "0" "$(sr_lines ask | /usr/bin/grep -c 'key=decide:D5 ')"
# The static row: the sheet recognises no ledger heading (`## Δn — `); a round is an event the reader folds.
op_count() { /usr/bin/grep -vE '^[[:space:]]*#' "$1" | /usr/bin/grep -cE 'Δ\[0-9\]\+ — '; }
OP_P="$TMPROOT/op-plant.sh"
printf '%s\n' "# a comment naming Δ[0-9]+ — is no parser" "  index(\$0, 1) { sub(/^## Δ[0-9]+ — /, \"\") }" > "$OP_P"
expect_eq "OP3a (control) the counter finds one parser in a file with one, and passes a comment by" "1" "$(op_count "$OP_P")"
printf '%s\n' "  \$0 ~ /^## Δ[0-9]+ — D[0-9]+ / { next }" >> "$OP_P"
expect_eq "OP3b (control) …and two in a file with a second" "2" "$(op_count "$OP_P")"
expect_eq "OP3 the sheet's code parses no ledger heading" "0" "$(op_count "${BIONIC_HOOKS_DIR}/poker/sitrep.sh")"

section "§SPAN: an ask closed with no opened= takes its span from the run's record, or the count says it is partial"
# fails-when: a closed waiver with no opened= adds no minute though the plan holds its span, the opened= it has is
# passed over for the record, a carry, which waits on the release card and never on you, counts its span, or an ask
# the record cannot time leaves the count unmarked.
sr_mw_world span
awk '/^\| T17 / { print; print "| T18 | 8 | integrate | Merge row · complexity: standard | — | 10 | REQ-1 | lib/t18.sh | — |"; next } { print }' \
  "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
SP_REC="record/wave-02-fx/critic-structure.md"
sr_ev "ev=proof|kind=review|head=$SR_H|evidence=$SP_REC|question=structure|reader=w-T2|result=flag|scope=whole|at=2026-10-06T12:00:00Z"
sr_ev "ev=finding|ref=$SP_REC#2|to=defer|by=fixture|words=a thing|at=2026-10-06T12:00:00Z"
sr_ev "ev=proof|kind=review|head=$SR_H|evidence=record/wave-02-fx/critic-evidence.md|question=evidence|reader=w-T1|result=fail|scope=whole|at=2026-10-06T13:00:00Z"
sr_ev "ev=waiver|question=evidence|head=$SR_H|by=Chris Lehman|said=waive it|at=2026-10-06T14:00:00Z"
SP_CARRY="carry:record:wave-02-fx:critic-structure.md:2"
sr_put_page 2026-10-06T13:00:00Z waive:evidence   # the waiver is put to you as the review fails, so its minutes are yours
sr_ask_ev "key=waive:evidence|reply=waive|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "SP1 a closed waiver with no opened=: from the review's fail line to the waived: line, 60 minutes, nothing partial" \
  "60 min: waive:evidence" "$(sr_m waste.waiting-on-you)"
sr_unask waive:evidence
sr_ask_ev "key=waive:evidence|sent=-|at=2026-10-06T13:30:00Z"; sr_ask_ev "key=waive:evidence|reply=waive|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "SP2 (control) the same waiver with opened= present uses it: 30 minutes" "30 min: waive:evidence" "$(sr_m waste.waiting-on-you)"
sr_unask waive:evidence
sr_ask_ev "key=$SP_CARRY|reply=ruled|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "SP3 a closed carry waits on the release card, an event, never on you: it counts no minute and is no ask left untimed (SP1 timed the waiver through the same reader)" \
  "0 min" "$(sr_m waste.waiting-on-you)"
sr_unask "$SP_CARRY"
sr_ask_ev "key=finding:record:wave-02-fx:nowhere.md:1|reply=ruled|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "SP4 a closed ask the record holds no span for: the count is marked partial and says how many asks it could not time" \
  "0 min partial, 1 ask not timed" "$(sr_m waste.waiting-on-you)"
sr_ask_ev "key=waive:evidence|reply=waive|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "SP4b …beside the asks it did time, whose minutes stand" "60 min partial, 1 ask not timed: waive:evidence" "$(sr_m waste.waiting-on-you)"

section "§WAITING: a waiver a failed review opens is not yours until it is put to you; from the put its minutes are"
# FIXTURE FIDELITY: §SPAN's world with its integrate row, the waiver opened as proof-add opens it on a failed review,
# and its put the release approval page that lists it (sr_put_page). fails-when: minutes are added with nothing put.
sr_mw_world waiting
awk '/^\| T17 / { print; print "| T18 | 8 | integrate | Merge row · complexity: standard | — | 10 | REQ-1 | lib/t18.sh | — |"; next } { print }' \
  "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_ask_ev "key=waive:adversarial|sent=-|title=waiver: adversarial|prompt=proof-add: the adversarial review failed: fix it, or waive adversarial|at=2026-10-06T13:00:00Z"
sr_run "$SR_PLAN"; WT_BEFORE="$(sr_m waste.waiting-on-you)"
sr_put_page 2026-10-06T20:00:00Z waive:adversarial
sr_run "$SR_PLAN"
expect_eq "WT-1 AC-27.1 open since 13:00Z and put at 20:00Z: the two hours to now are yours, the seven before them are not" \
  "0 min|120 min: waive:adversarial" "$WT_BEFORE|$(sr_m waste.waiting-on-you)"

section "§WAITS: a held or pending task's note names everything it waits on, in words, never a count of the rest"
# fails-when: a note names one read and counts the others (`waits on step 8 +5`), or prints a read's token (approval:release,
# proof:review, head, merge) where the words belong.
sr_world waits "6 6 12 12"
awk '{ print } /^canonical_sdlc_version: 15$/ { print "regression: no" }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
awk -F'|' 'BEGIN { OFS = "|" } $2 == " T5 " && NF > 9 { $6 = " approval:release, approval:D4 " } { print }
  /^\| T17 / {
    print "| T18 | 8 | integrate | Merge row · complexity: standard | approval:release, T8, approval:D4 | 10 | REQ-1 | lib/t18.sh | — |"
    print "| T19 | 9 | close | Close · complexity: standard | — | 10 | REQ-1 | .bionic/docs/record/wave-02-fx/close.md | — |" }' \
  "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z"
sr_ledger_put D4 "the width" "$SR_D_WAIT"
sr_run "$SR_PLAN"
expect_eq "WA0 precondition: the sheet prints (exit 0), T18 held, T19 pending, T5 held on what it reads" "0|held|pending|held" \
  "$RC|$(sr_f "$(sr_task T18)" state)|$(sr_f "$(sr_task T19)" state)|$(sr_f "$(sr_task T5)" state)"
expect_eq "WA1 T18 names its six reads in words, in the order read: the step, the reviews, the build, the two approvals and the writer" \
  "waits on step 8, the reviews, the last build row landing, your approval of the release, 4/8 and your approval of D4" \
  "$(sr_f "$(sr_task T18)" note)"
expect_eq "WA2 T19 names its step and the merge" "waits on step 9 and the merge" "$(sr_f "$(sr_task T19)" note)"
expect_eq "WA3 T5, building, is held on both approvals and names both" \
  "waits on your approval of the release and your approval of D4" "$(sr_f "$(sr_task T5)" note)"
expect_eq "WA4 one read alone: T12 names the release approval, T9 its writer by label" \
  "waits on your approval of the release|waits on 4/8" "$(sr_f "$(sr_task T12)" note)|$(sr_f "$(sr_task T9)" note)"
expect_eq "WA5 no note counts what it leaves out (WA1 read the notes of the same sheet)" "0" \
  "$(sr_tasks_f note | /usr/bin/grep -cE ' \+[0-9]+$')"

section "§PR-WAIT: with the pull request open and no landing, the sheet names it as what the run waits on and the reader's ready set is empty"
# fails-when: the sheet of a run whose request stands says nothing of it, or the reader still offers the integrate row as ready
# (every row but the integrate row has landed, step 8 is current).
SR_REPLY_R="$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh"
sr_world prwait "6 6 12 12"
for sr_i in 5 6 7 8 9 10 11 12 13 14 15 16 17; do sr_state "T$sr_i" landed; done
awk '/^\| T17 / { print; print "| T18 | 8 | integrate | Merge row · complexity: standard | — | 10 | REQ-1 | lib/t18.sh | — |"; next } { print }' \
  "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_ev "ev=step|n=8|at=2026-10-06T21:00:00Z"
sr_ev "ev=proof|kind=regression|head=$SR_C1|rc=0|at=2026-10-06T21:10:00Z"
sr_ev "ev=proof|kind=review|head=$SR_C1|rc=0|result=pass|at=2026-10-06T21:11:00Z"
sr_ready() { bash "$SR_REPLY_R" "$SR_PLAN" stop 2>&1 | sed -n 's/^ready=//p'; }
sr_run "$SR_PLAN"
expect_eq "PW0 control: no request is recorded, so the reader offers the integrate row and the sheet's note names no pull request" "T18|0" \
  "$(sr_ready)|$(sr_f "$(sr_task T18)" note | /usr/bin/grep -c 'pull request')"
sr_ev "ev=published|part=pr|url=https://example.invalid/pull/1|branch=wave/02-fx|commit=$SR_C1|base=main|by=publish|at=2026-10-06T21:30:00Z"
sr_run "$SR_PLAN"
expect_eq "PW1 the request open: the sheet's integrate row names it, and the merge as the person's" \
  "waits on your merge of the pull request https://example.invalid/pull/1" "$(sr_f "$(sr_task T18)" note)"
expect_eq "PW2 …the reader's ready set is empty (PW0 read it through the same question)" "" "$(sr_ready)"
expect_eq "PW3 …and the row has not landed: the sheet counts it open, pending" "pending" "$(sr_f "$(sr_task T18)" state)"
sr_ask_ev "key=pr-closed:wave:02-fx|sent=-|title=the pull request was closed unmerged|at=2026-10-06T21:40:00Z"
sr_run "$SR_PLAN"
expect_eq "PW4 the host closed it unmerged (its ask open): the sheet no longer says the run waits on that request (PW1 named it before)" "0" \
  "$(sr_f "$(sr_task T18)" note | /usr/bin/grep -c 'pull request')"

section "§KINDS: an unruled matrix row (row:) and an unread ruling (ruling:) open on the register are asks on the sheet"
# fails-when: either is open and missing from the sheet.
sr_world kinds "6 6 12 12"
sr_ask_ev "key=row:AC-2.1|sent=-|title=ruling: row AC-2.1|at=2026-10-06T21:00:00Z"
sr_ask_ev "key=ruling:r9|sent=-|title=ruling unread: T5|prompt=poker: NOT-LANDED T5 — w-T5 ended (MET) with an orchestrator ruling unread (r9); the row holds until a writer reads it: re-dispatch the row, or drop it|at=2026-10-06T21:01:00Z"
sr_run "$SR_PLAN"
expect_eq "KI1 the open row: and ruling: asks are on the sheet, raised at their local times" "row:AC-2.1 2:00 PM|ruling:r9 2:01 PM" \
  "$(sr_lines ask | while IFS= read -r l; do printf '%s %s\n' "$(sr_f "$l" key)" "$(sr_f "$l" raised)"; done | sr_join)"
# fails-when: the ruling ask reads holds=nothing or blocks=no while its reply names a row the tick holds (the reply is the one the
# tick writes when a row holds until its writer reads a ruling).
expect_eq "KI1b the ruling ask holds the row its reply names, and so blocks (the open row: ask beside it holds nothing)" \
  "4/5|yes|nothing|no" \
  "$(sr_f "$(sr_ask ruling:r9)" holds)|$(sr_f "$(sr_ask ruling:r9)" blocks)|$(sr_f "$(sr_ask row:AC-2.1)" holds)|$(sr_f "$(sr_ask row:AC-2.1)" blocks)"
sr_close_ask ruling:r9
sr_run "$SR_PLAN"
expect_eq "KI2 the ruling read and closed: its ask is gone, the row's stays" "row:AC-2.1" \
  "$(sr_lines ask | while IFS= read -r l; do sr_f "$l" key; done | sr_join)"
sr_run --line "$SR_PLAN"
expect_eq "KI3 …and the Patrol's status counts the one left" "owed: 1" "$(printf '%s\n' "$OUT" | /usr/bin/grep -oE 'owed: [0-9]+')"

section "§CLOCK: every clock time on the sheet is local and 12-hour, under a pinned zone"
# fails-when: a UTC or 24-hour time prints; sr_times reads every h:mm on a sheet.
sr_times() { printf '%s\n' "$1" | /usr/bin/grep -oE '[0-9]{1,2}:[0-9]{2}(:[0-9]{2})?( ?[AaPp][Mm])?Z?'; }
sr_bad_times() { sr_times "$1" | /usr/bin/grep -vE '^([1-9]|1[0-2]):[0-5][0-9] (AM|PM)$'; }
expect_eq "CL0 the time reader, proved on known strings: it reads a 12-hour time, a 24-hour one and an ISO instant" "3:06 AM|15:00|20:00:00Z" \
  "$(sr_times 'landed 3:06 AM, then 15:00 and 2026-10-06T20:00:00Z' | sr_join)"
expect_eq "CL0b …and the bad-time filter keeps the two that are not local 12-hour" "15:00|20:00:00Z" \
  "$(sr_bad_times 'landed 3:06 AM, then 15:00 and 2026-10-06T20:00:00Z' | sr_join)"
expect_eq "CL1 the sheet of every fact kind holds a dozen clock times or more, every one local and 12-hour" "yes|" \
  "$([ "$(sr_times "$SR_SHEET" | /usr/bin/grep -c .)" -ge 12 ] && echo yes)|$(sr_bad_times "$SR_SHEET" | sr_join)"
expect_eq "CL2 …and no ISO instant and no UTC word anywhere on it" "0|0" \
  "$(printf '%s\n' "$SR_SHEET" | /usr/bin/grep -cE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]')|$(printf '%s\n' "$SR_SHEET" | /usr/bin/grep -cw 'UTC')"
sr_sheet_world clock-late
SR_AT=$((SR_NOW + 9 * 3600)) sr_run "$SR_PLAN"
expect_eq "CL3 run past local midnight: the times still read 12-hour, those on another day with their date after" "yes|landed 3:06 AM 2026-10-06|" \
  "$([ "$(sr_times "$OUT" | /usr/bin/grep -c .)" -ge 12 ] && echo yes)|$(sr_f "$(sr_task T1)" note)|$(sr_bad_times "$OUT" | sr_join)"

section "§GONE: the Score's indicator writers, the review rows, the grade verb and its log are gone from the code and the tests; the grade verb is an unknown word"
# fails-when: a writer remains or the grade verb exits 0; a planted copy of one writer proves the search reads what it is pointed at.
SR_GONE_RE="$(printf '%s' 'pages_read' 'ings|sitrep_sche' 'dule|sitrep_deci' 'sions|sitrep_go' 'als|sitrep_gr' 'ade|sitrep-gra' 'de/v1|sitrep[.]l' 'og|sitrep gr' 'ade|SITREP_MARK_NE' 'AR|sitrep_task_li' 'nes')"
SR_REPO_ROOT="$(cd "${BIONIC_HOOKS_DIR}/.." && pwd -P)"
mkdir -p "$TMPROOT/gone-plant"; printf '%s\n' "$(printf '%s' 'sitrep_go' 'als() {')" > "$TMPROOT/gone-plant/x.sh"
expect_eq "GO0 the search finds a planted writer" "1" \
  "$(/usr/bin/grep -rlE --include='*.sh' "$SR_GONE_RE" "$TMPROOT/gone-plant" | /usr/bin/grep -c .)"
expect_eq "GO1 no writer or reader of an indicator line, a review row, the grade or its log in hooks/, payload/scripts/ or tests/" "" \
  "$(/usr/bin/grep -rnE --include='*.sh' "$SR_GONE_RE" "$SR_REPO_ROOT/hooks" "$SR_REPO_ROOT/payload/scripts" "$SR_REPO_ROOT/tests" | cut -c1-160)"
sr_world gone "6 6 12 12"
sr_run "$SR_PLAN"
SR_GONE_RC0="$RC"
sr_run "$(printf '%s' 'gra' 'de')" A x "$SR_PLAN"
expect_eq "GO2 the sheet prints (0); the grade verb is refused as an unknown word (2), and nothing is written" "0|2|1|no" \
  "$SR_GONE_RC0|$RC|$(printf '%s\n' "$ERR" | /usr/bin/grep -c 'unknown word')|$([ -e "$SR_DIR/$(printf '%s' 'sitrep.l' 'og')" ] && echo yes || echo no)"
sr_run "$(printf '%s' '--ba' 'sis')" "$SR_PLAN"
expect_eq "GO3 the close's arithmetic is on the sheet; its own flag is the usage error (2)" "2" "$RC"

section "§ORDER: the task lines are in execution order — done by landing time, hand landings included; in flight by place on the line with what each is doing; the rest in dependency order"
sr_world order-run "60 6 12 12"
awk '/^\| T10 \| / { sub(/\| — \| 30 \|/, "| lib/t11.sh | 30 |") } { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
awk '!/^run\/v1\|ev=published\|row=T3\|/' "$SR_REC" > "$SR_REC.t" && mv "$SR_REC.t" "$SR_REC"
sr_ev "ev=published|row=T3|kind=hand|by=Dana Fixture (the orchestrator)|why=merged by hand on its greens|at=2026-10-06T10:50:00Z"
SR_CAND="$(printf 'd%.0s' $(seq 40))"
sr_ev "ev=ready|row=T8|name=w-T8|commit=$SR_C1|branch=wt/02-T8|tree=$SR_REPO/.worktrees/02-T8|suites=a.test.sh,b.test.sh|debt=-|carrier=1:x|at=2026-10-06T13:05:00Z"
sr_ev "ev=ready|row=T6|name=w-T6|commit=$SR_C1|branch=wt/02-T6|tree=$SR_REPO/.worktrees/02-T6|suites=a.test.sh|debt=-|carrier=1:x|at=2026-10-06T13:30:00Z"
sr_ev "ev=candidate|row=T8|base=$SR_C1|commit=$SR_CAND|tree=/landing/1|at=2026-10-06T13:35:00Z"
sr_ev "ev=verdict|row=T8|commit=$SR_CAND|suite=a.test.sh|result=green|log=/rec/T8a.log|at=2026-10-06T13:50:00Z"
sr_ev "ev=ready|row=T5|name=w-T5|commit=$SR_C1|branch=wt/02-T5|tree=$SR_REPO/.worktrees/02-T5|suites=a.test.sh|debt=-|carrier=1:x|at=2026-10-06T13:40:00Z"
sr_run "$SR_PLAN"
expect_eq "ORD0 precondition: the world prints (rc 0), four of its seventeen tasks done" "0|4 tasks, 120 of 600 min, 20%|13 tasks, 480 min" \
  "$RC|$(sr_m work.landed)|$(sr_m work.left)"
expect_eq "ORD1 done by landing time, the hand landing among them, then in flight by place on the line, then building" \
  "T2|T3|T1|T4|T8|T6|T5|T7" "$(sr_tasks_f id | head -8 | sr_join)"
expect_eq "ORD2 …each saying what it does: by hand, in its landing with its suites, queued behind the one before it, building" \
  "landed 3:50 AM by hand|in its landing, 1 of 2 suites green|queued behind 4/8|queued behind 4/6|building" \
  "$(for t in T3 T8 T6 T5 T7; do sr_f "$(sr_task "$t")" note; done | sr_join)"
expect_eq "ORD3 the rest in dependency order: T11, which T10 reads, before T10" "yes" \
  "$(sr_tasks_f id | awk '$0 == "T11" { a = NR } $0 == "T10" { b = NR } END { print (a && b > a) ? "yes" : "no" }')"

section "§METRICS: correctness, waste and suite runs are numbers read from the record; a planted change moves each"
sr_world metrics "6 6 12 12"
sr_run "$SR_PLAN"
expect_eq "ME0 the clean world: its one suite green at its last run, no whole run, no review, no finding; nothing discarded, no minute idle" \
  "1: 1 green, 0 red|not run yet|0 passed, 0 failed, 0 running|0|0 tasks, 0 min|0 of 4|0 min" \
  "$(sr_correct)|$(sr_waste)"
sr_ev "ev=verdict|row=T8|commit=$SR_C1|suite=a.test.sh|result=red|log=/rec/T8.log|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "ME1 a red at head: the suite red at its last run, its task failed" "1: 0 green, 1 red|failed" \
  "$(sr_m tests.suites-run)|$(sr_f "$(sr_task T8)" state)"
sr_ev "ev=verdict|row=T8|commit=$SR_C1|suite=a.test.sh|result=green|log=/rec/T8b.log|at=2026-10-06T15:00:00Z"
sr_run "$SR_PLAN"
expect_eq "ME2 …answered by a later green: the suite green at its last run, the task running again" "1: 1 green, 0 red|running" \
  "$(sr_m tests.suites-run)|$(sr_f "$(sr_task T8)" state)"
printf 'reviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/t1.sh:3 the thing breaks\nshown: 1 bash tests/x.test.sh\n' "$SR_C1" "$SR_H" > "$SR_DIR/critic.md"
sr_ev "ev=proof|kind=review|head=$SR_H|evidence=record/wave-02-fx/critic.md|question=adversarial|reader=crit|result=fail|scope=piece|at=2026-10-06T20:00:00Z"
sr_run "$SR_PLAN"
SR_ME3="$(sr_correct)"
printf 'reviewed: %s..%s\nfindings: 2\nfinding: 1 S2 on lib/t1.sh:3 the thing breaks\nfinding: 2 S1 on lib/t2.sh:4 and so does this\nshown: 1 bash tests/x.test.sh\nshown: 2 bash tests/y.test.sh\n' "$SR_C1" "$SR_H" > "$SR_DIR/critic.md"
sr_run "$SR_PLAN"
expect_eq "ME3 one failing review with one open S2 finding, then the same record holding an S1 too" \
  "1: 1 green, 0 red|not run yet|0 passed, 1 failed, 0 running|1|2|2" \
  "$SR_ME3|$(sr_m findings.open)|$(sr_f "$(sr_lines review)" open-findings)"
sr_world metrics-runs "6 6 12 12"
sr_ev "ev=verdict|row=T8|commit=$SR_C1|suite=a.test.sh|result=discarded|log=/rec/T8.log|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
SR_ME4="$(sr_waste)"
printf 'key=a.test.sh\nkind=landing\nwho=%s:w-T9\ntree=%s/.worktrees/02-T9\nasked=%d\nholder=-\nadmitted=%d\nended=%d\nrc=137\npromise=5:0.1:30\n' \
  "$SID" "$(cd "$SR_REPO" && pwd -P)" "$((SR_NOW - 600))" "$((SR_NOW - 590))" "$((SR_NOW - 300))" > "$SR_GATE/requests/3"
sr_run "$SR_PLAN"
expect_eq "ME4 a discarded run, then a run killed at the gate: each counts as discarded, of every suite run" "0 tasks, 0 min|1 of 5|0 min|0 tasks, 0 min|2 of 6|0 min" \
  "$SR_ME4|$(sr_waste)"
sr_ev "ev=drop|row=T15|why=fixture|at=2026-10-06T15:30:00Z"; sr_ev "ev=drop|row=T16|why=fixture|at=2026-10-06T15:30:00Z"
sr_stop t2 16:00:00 3 1 T9 "" 1 T9 1
sr_stop t3 17:12:00 4 0 "" T9 0 "" 0
sr_run "$SR_PLAN"
expect_eq "ME5 two tasks dropped and a 72-minute idle turn: the waste in numbers; the dropped tasks leave the count" \
  "2 tasks, 60 min|2 of 6|72 min|4 tasks, 120 of 540 min, 22%" "$(sr_waste)|$(sr_m work.landed)"
bash -c '. "$1/log.sh" && RUN_LOG="$2" LOG_AT=2026-10-06T18:00:00Z log_append stop "session=$3" turn=t4 current=4 state=ok ceiling= width=4 open=3 free=1 ready=T9 launched= declined= missed=1 idle=T9 room=1' \
  _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$SR_DIR/run.log" "$SID"
sr_run "$SR_PLAN"
expect_eq "ME5c …and a turn's end written to the run's log counts too: 72 and 240 minutes" "312 min" "$(sr_m waste.ready-unstarted)"

sr_world metrics-standing "6 6 12 12"
sr_ev "ev=standing|head=$SR_H|suite=b.test.sh|lines=2|log=/rec/standing-b.log|cause=code|against=-|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "ME6 a suite red standing at the head is a suite red at its last run, and no task is failed by it" "2: 1 green, 1 red|0" \
  "$(sr_m tests.suites-run)|$(sr_tasks_f state | /usr/bin/grep -c '^failed$')"
sr_ev "ev=standing|head=$SR_H|suite=b.test.sh|lines=2|log=/rec/standing-b2.log|cause=code|against=-|at=2026-10-06T14:30:00Z"
sr_ev "ev=standing|head=$SR_H|suite=c.test.sh|lines=1|log=/rec/standing-c.log|cause=environment|against=stamp|at=2026-10-06T14:31:00Z"
sr_ev "ev=verdict|row=T7|commit=$SR_C1|suite=d.test.sh|result=red|log=/rec/T7d.log|at=2026-10-06T14:40:00Z"
sr_run "$SR_PLAN"
expect_eq "ME6b a suite standing twice counts once; a standing suite and a row's own red add: three suites red, T7 failed" "4: 1 green, 3 red|1" \
  "$(sr_m tests.suites-run)|$(sr_tasks_f state | /usr/bin/grep -c '^failed$')"
sr_ev "ev=verdict|row=T6|commit=$SR_C1|suite=c.test.sh|result=red|log=/rec/T6c.log|at=2026-10-06T14:50:00Z"
sr_run "$SR_PLAN"
expect_eq "ME6c a row's red of a suite already standing is one red, not two: still three" "4: 1 green, 3 red|2" \
  "$(sr_m tests.suites-run)|$(sr_tasks_f state | /usr/bin/grep -c '^failed$')"
sr_ev "ev=verdict|row=T5|commit=$SR_C1|suite=b.test.sh|result=green|log=/rec/T5b.log|at=2026-10-06T15:00:00Z"
sr_run "$SR_PLAN"
expect_eq "ME6d a later green of the standing suite answers it: two suites red" "4: 2 green, 2 red" "$(sr_m tests.suites-run)"

sr_world metrics-reviews "6 6 12 12"
for f in s1 s2 a1 a2 e1; do printf 'reviewed: %s..%s\nfindings: 0\n' "$SR_C1" "$SR_H" > "$SR_DIR/$f.md"; done
sr_ev "ev=proof|kind=review|head=$SR_H|evidence=record/wave-02-fx/s1.md|question=structure|reader=c1|result=pass|scope=whole|at=2026-10-06T19:00:00Z"
sr_ev "ev=proof|kind=review|head=$SR_H|evidence=record/wave-02-fx/a1.md|question=adversarial|reader=c2|result=fail|scope=piece|at=2026-10-06T19:05:00Z"
sr_ev "ev=proof|kind=review|head=$SR_H|evidence=record/wave-02-fx/e1.md|question=evidence|reader=a1|result=pass|scope=whole|at=2026-10-06T19:10:00Z"
sr_ev "ev=proof|kind=review|head=$SR_H|evidence=record/wave-02-fx/s2.md|question=structure|reader=c3|result=fail|scope=whole|at=2026-10-06T20:00:00Z"
sr_ev "ev=proof|kind=review|head=$SR_H|evidence=record/wave-02-fx/a2.md|question=adversarial|reader=c4|result=pass|scope=piece|at=2026-10-06T20:05:00Z"
sr_run "$SR_PLAN"
expect_eq "RV1 five results of reviews, a line for each one standing, and the count by question and scope at its latest: 2 passed, 1 failed" \
  "5|a1.md a2.md e1.md s1.md s2.md|2 passed, 1 failed, 0 running" \
  "$(sr_lines review | /usr/bin/grep -c .)|$(sr_lines review | sed 's/.*record=record\/wave-02-fx\///' | sort | tr '\n' ' ' | sed 's/ $//')|$(sr_m reviews)"

sr_judged() {
  local b r q; SR_SCALE=task sr_world "judged-$1" "6 6 12 12"; printf '.bionic\n' > "$SR_REPO/.gitignore"; mkdir -p "$SR_REPO/lib"
  printf 'one\n' > "$SR_REPO/lib/x.sh"; git -C "$SR_REPO" add -A; git -C "$SR_REPO" -c user.name=f -c user.email=f@example.invalid commit -qm base
  git -C "$SR_REPO" checkout -qb wave/02-fx; b="$(git -C "$SR_REPO" rev-parse HEAD)"; SR_JC="$(sr_jcommit two)"
  awk -v b="$b" 'NR > 1 && /^---$/ && !d { print "rigor: single"; print "base-sha: " b; d = 1 } { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
  for r in evidence:pass structure:pass "adversarial:$1"; do q="${r%%:*}"
    { printf 'question: %s\nresult: %s\nscope: piece\nreviewed: %s..%s\n' "$q" "${r#*:}" "${b:0:10}" "${SR_JC:0:10}"
      if [ "$q" = adversarial ] && [ -n "${2:-}" ]; then printf 'findings: 1\n%s\n' "$2"; else printf 'findings: 0\n'; fi; } > "$SR_DIR/$q.md"
    sr_ev "ev=proof|kind=review|head=$SR_JC|evidence=record/wave-02-fx/$q.md|question=$q|reader=c-$q|result=${r#*:}|scope=piece|at=2026-10-06T19:00:00Z"
  done
}
sr_jcommit() { printf '%s\n' "$1" > "$SR_REPO/lib/x.sh"; git -C "$SR_REPO" -c user.name=f -c user.email=f@example.invalid commit -qam "$1"; git -C "$SR_REPO" rev-parse HEAD; }
sr_junit() { sr_d reviews | sed -n 's/.* · unit: \(.*\) · source: .*/\1/p'; }
sr_judged pass; sr_run "$SR_PLAN"
expect_eq "RV2 a judged page whose three readings passed at the head: the judge's count, as it printed before" \
  "as the judge reads it|3 passed, 0 failed, 0 running|count passed, failed, running" \
  "$(sr_d reviews | /usr/bin/grep -o 'as the judge reads it')|$(sr_m reviews)|$(sr_junit)"
sr_judged flag 'finding: 1 S3 off lib/x.sh:1 a name could be plainer'; sr_run "$SR_PLAN"
expect_eq "RV3 …the adversarial reading flagged, its range covered: neither passed nor failed, its own count, named in the unit" \
  "2 passed, 0 failed, 1 not passed, 0 running|count passed, failed, not passed, running" "$(sr_m reviews)|$(sr_junit)"
sr_jcommit three >/dev/null; sr_run "$SR_PLAN"
expect_eq "RV4 …a code commit past the readings leaves every question uncovered: none passed" "0 passed, 0 failed, 3 not passed, 0 running" "$(sr_m reviews)"

sr_world metrics-suites "6 6 12 12"
sr_run "$SR_PLAN"
expect_eq "SU0 the clean world: its one suite green at its last run, and no whole run yet" \
  "1: 1 green, 0 red|not run yet" "$(sr_m tests.suites-run)|$(sr_m tests.whole-run)"
sr_ev "ev=verdict|row=T8|commit=$SR_C1|suite=tests/b.test.sh|result=red|log=/rec/T8b.log|at=2026-10-06T14:00:00Z"
sr_ev "ev=verdict|row=T5|commit=$SR_C1|suite=c.test.sh|result=red|log=/rec/T5c.log|at=2026-10-06T14:05:00Z"
sr_ev "ev=verdict|row=T6|commit=$SR_C1|suite=c.test.sh|result=green|log=/rec/T6c.log|at=2026-10-06T14:10:00Z"
sr_ev "ev=verdict|row=T6|commit=$SR_C1|suite=c.test.sh|result=discarded|log=/rec/T6c2.log|at=2026-10-06T14:12:00Z"
sr_ev "ev=verdict|row=regression|commit=$SR_H|suite=z.test.sh|result=green|log=/rec/z.log|admitted=-|width=-|kind=regression|at=2026-10-06T14:20:00Z"
sr_ev "ev=verdict|row=regression|commit=$SR_H|suite=y.test.sh|result=red|log=/rec/y.log|admitted=-|width=-|kind=regression|at=2026-10-06T14:21:00Z"
sr_run "$SR_PLAN"
expect_eq "SU1 three suites by their last verdict (a discarded run is none); the whole run's own verdicts with no proof are no whole run; the reviews after" \
  "3: 2 green, 1 red|not run yet|0 passed, 0 failed, 0 running|0" \
  "$(sr_correct)"
SR_H2="$(printf 'b%.0s' $(seq 40))"
sr_ev "ev=proof|kind=regression|head=$SR_H2|evidence=record/wave-02-fx/regression-run-$SR_H2.log|at=2026-10-06T15:00:00Z"
sr_run "$SR_PLAN"
expect_eq "SU2 a whole run proved at a head this repository does not hold: red at its head, which is not behind the working head" \
  "red at bbbbbbbb, not in this head's history" "$(sr_m tests.whole-run)"
awk 'NR > 1 && /^---$/ && !d { print "regression: no"; d = 1 } { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_run "$SR_PLAN"
expect_eq "SU3 a plan that owes no whole run says so, beside the suites it ran" "3: 2 green, 1 red|not run (regression: no, Step 0)" "$(sr_m tests.suites-run)|$(sr_m tests.whole-run)"

section "§WHOLE: the whole run reads green only at the head it ran at with nothing owed; anywhere else it is red, the landings since it counted"
# fails-when: a proof line reads green whatever its owed= says; or a head past it reads red with only docs landed (WH3, WH4)
# or green with a code path landed (WH5); or the landings since the whole run go uncounted, or a count of one says landings.
sr_proof() {
  awk '!/^run\/v1\|ev=proof\|kind=regression\|/' "$SR_REC" > "$SR_REC.t" && mv "$SR_REC.t" "$SR_REC"
  sr_ev "ev=proof|kind=regression|head=$1|evidence=record/wave-02-fx/regression-run-$1.log${2:+|owed=$2}|at=2026-10-06T15:00:00Z"
}
sr_commit() {
  mkdir -p "$(dirname "$SR_REPO/$1")"; printf 'x\n' >> "$SR_REPO/$1"
  ( cd "$SR_REPO" && git add -A >/dev/null 2>&1 && git -c user.email=t@t -c user.name=t commit -qm "$1" >/dev/null 2>&1 )
  git -C "$SR_REPO" branch -f wave/02-fx HEAD >/dev/null 2>&1
}
sr_world whole-head "6 6 12 12"
sr_commit lib/a.sh
SR_F="$(git -C "$SR_REPO" rev-parse wave/02-fx)"
sr_proof "$SR_F"
sr_run "$SR_PLAN"
expect_eq "WH1 a whole run at the working head with nothing owed: green at that head" "green at ${SR_F:0:8}" "$(sr_m tests.whole-run)"
sr_proof "$SR_F" b.test.sh
sr_run "$SR_PLAN"
expect_eq "WH2 the same whole run with a suite owed: red at the working head, no landing since" "red at ${SR_F:0:8}, 0 landings before this head" "$(sr_m tests.whole-run)"
sr_proof "$SR_F"
sr_commit README.md
sr_run "$SR_PLAN"
expect_eq "WH3 the green whole run with one docs landing past it: green at the whole run's head, one landing since moved no code" "green at ${SR_F:0:8}, 1 landing since moved no code" "$(sr_m tests.whole-run)"
sr_commit CHANGELOG.md
sr_run "$SR_PLAN"
expect_eq "WH4 …and with two: two landings since" "green at ${SR_F:0:8}, 2 landings since moved no code" "$(sr_m tests.whole-run)"
sr_commit payload/x.sh; sr_run "$SR_PLAN"
expect_eq "WH5 …and a third that moved a code path: red at the whole run's head, three landings before this head" "red at ${SR_F:0:8}, 3 landings before this head" "$(sr_m tests.whole-run)"

section "§FORECAST: the predicted close is the longest chain left, from now, at 1× until three landed tasks measure their own time; no typed number moves it, and admitting more never shortens one chain"
sr_world forecast "6 6 12 12"
sr_run "$SR_PLAN"
expect_eq "FC1 the predicted close is the chain from now at 1×; the forecast end is the approval plus the 48 h forecast" \
  "5:30 PM|5:30 PM|4/8 → 4/9, 150 min|48 h, ends 3:00 AM 2026-10-08" \
  "$(sr_m close.predicted)|$(sr_m close.unscaled)|$(sr_m close.chain)|$(sr_m clock.forecast)"
SR_FC1="$(sr_m close.predicted)"
awk '{ sub(/^forecast: 48h$/, "forecast: 24h") } { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_run "$SR_PLAN"
expect_eq "FC2 a typed number moves nothing: the forecast halved, the predicted close is the same while the forecast end moved" \
  "$SR_FC1|24 h, ends 3:00 AM 2026-10-07" "$(sr_m close.predicted)|$(sr_m clock.forecast)"
sr_world forecast-late "6 6 12 12"
SR_AT=$((SR_NOW - 6 * 3600)) sr_run "$SR_PLAN"; SR_FC8="$(sr_m close.predicted)"
SR_AT=$((SR_NOW + 12 * 3600)) sr_run "$SR_PLAN"; SR_FC9="$(sr_m close.predicted)"
SR_AT=$((SR_NOW + 8 * 3600 + 1800)) sr_run "$SR_PLAN"
expect_eq "FC8 at 9:00 AM and at 3:00 AM the next morning, now's own day: no date; at 11:30 PM it is past midnight, dated" \
  "11:30 AM|5:30 AM|2:00 AM 2026-10-07" "$SR_FC8|$SR_FC9|$(sr_m close.predicted)"
sr_world one-chain "6 6 12 12"
awk -F'|' 'BEGIN { OFS = "|" }
  $2 ~ /^ T([5-9]|1[0-7]) $/ { n = $2; gsub(/[ T]/, "", n); if (n + 0 > 5) $6 = " T" (n - 1) " " }
  { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_run "$SR_PLAN"; SR_OC2="$(sr_m close.predicted)"
for i in 3 4; do
  printf 'key=a.test.sh\nkind=landing\nwho=%s:w-T%d\ntree=/elsewhere/project\nasked=%d\nholder=%s:\nadmitted=%d\npromise=5:0.1:30\n' \
    "$SID" "$((i + 4))" "$((SR_NOW - 600))" "$$" "$((SR_NOW - 590))" > "$SR_GATE/requests/$i"
done
sr_run "$SR_PLAN"
expect_eq "FC11 precondition: the chain is every open task" "4/5 → 4/6 → 4/7 → 4/8 → 4/9 → 4/10 → 4/11 → 4/12 → 4/13 → 4/14 → 4/15 → 4/16 → 4/17, 480 min" \
  "$(sr_m close.chain)"
expect_eq "FC12 admitted 2 then 4 on one chain: the predicted close does not move, 480 min at 1× either way" \
  "11:00 PM|$SR_OC2" "$(sr_m close.predicted)|$SR_OC2"

section "§PACE: the close is scaled by the landed tasks' own time, launch to landing, over their size, once three have landed; read from the rosters' launches and the landing record's headers, never from the approval"
sr_world pace "5 5 5 5"
sr_launch T1 09:35:00; sr_launch T2 10:05:00; sr_launch T3 10:35:00; sr_launch T4 11:20:00
sr_run "$SR_PLAN"
expect_eq "PA1 four landings: their own time against their size, and the close scaled by it" \
  "4 tasks, 135 min against 120 sized min|5:49 PM|5:30 PM" "$(sr_m work.task-time)|$(sr_m close.predicted)|$(sr_m close.unscaled)"
sr_ev "ev=published|row=T1|commit=$SR_H|kind=queue|by=-|why=-|at=2026-10-06T12:30:00Z"
sr_ev "ev=published|row=—|commit=$SR_C1|kind=queue|by=-|why=-|at=2026-10-06T13:00:00Z"
sr_ev "ev=published|row=T99|commit=$SR_C1|kind=queue|by=-|why=-|at=2026-10-06T13:00:00Z"
sr_run "$SR_PLAN"
expect_eq "PA1b a re-landed row counts once, to its later header; a header naming no row of the plan counts nothing" \
  "4 tasks, 280 min against 120 sized min" "$(sr_m work.task-time)"
sr_world pace-zero none
sr_run "$SR_PLAN"
expect_eq "PA2 no landing: the chain at 1×, nothing landed to measure" \
  "5:30 PM|0 tasks: none has landed|yes" \
  "$(sr_m close.predicted)|$(sr_m work.task-time)|$(sr_d close.predicted | /usr/bin/grep -q 'at 1×: 0 landed build tasks have a launch and a landing on record, under 3' && echo yes)"
sr_unlaunch() { awk -v r="|row=$1" 'substr($0, length($0) - length(r) + 1) != r' "$SR_REPO/.bionic/tmp/roster-$SID.state" > "$SR_REPO/.bionic/tmp/r.t" && mv "$SR_REPO/.bionic/tmp/r.t" "$SR_REPO/.bionic/tmp/roster-$SID.state"; }
sr_world pace-two "5 5 5 5"
sr_launch T1 09:35:00; sr_launch T2 10:05:00
sr_run "$SR_PLAN"
expect_eq "PA4 two landings: their time counted, the rows with no landing header said (precondition)" \
  "2 tasks, 60 min against 60 sized min; 2 landed tasks with no launch or landing on record" "$(sr_m work.task-time)"
expect_eq "PA4b …the close is the chain at 1×, and the basis says 2, under 3" "5:30 PM|yes" \
  "$(sr_m close.predicted)|$(sr_d close.predicted | /usr/bin/grep -q 'at 1×: 2 landed build tasks have a launch and a landing on record, under 3' && echo yes)"
sr_run --line "$SR_PLAN"
expect_eq "PA4c …and the Patrol's status carries it" "close 5:30 PM" "${OUT##* · }"
sr_unlaunch T2
sr_run "$SR_PLAN"
expect_eq "PA4d one landing: the same, said for 1" "yes" \
  "$(sr_d close.predicted | /usr/bin/grep -q 'at 1×: 1 landed build task has a launch and a landing on record, under 3' && echo yes)"
sr_world pace-three "5 5 5 5"
sr_launch T1 09:35:00; sr_launch T2 10:05:00; sr_launch T3 10:35:00
sr_run "$SR_PLAN"
expect_eq "PA4e three landings scale the chain: 90 min against 90, the basis names them, and no 1× stands" "5:30 PM|yes|0" \
  "$(sr_m close.predicted)|$(sr_d close.predicted | /usr/bin/grep -q 'scaled by the 3 landed build tasks.* 90 min over 90 sized min' && echo yes)|$(sr_d close.predicted | /usr/bin/grep -c 'under 3')"
SR_APPROVED=none sr_world pace-unapproved "5 5 5 5"
sr_launch T1 09:35:00; sr_launch T2 10:05:00; sr_launch T3 10:35:00; sr_launch T4 11:20:00
sr_run "$SR_PLAN"
expect_eq "PA3 landings under an unapproved plan: their own time measured, no close predicted" \
  "4 tasks, 135 min against 120 sized min|-" "$(sr_m work.task-time)|$(sr_m close.predicted)"
SR_SCALE=wave sr_world floor none
sr_prev 72 wave
sr_run "$SR_PLAN"
expect_eq "PA5 a delivered run at the same scale lends no pace: the chain at 1×, and no line names that run" "5:30 PM|0" \
  "$(sr_m close.predicted)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'wave-40')"

section "§CLOSE-CASES: the forecast end is the Step-3 approval plus the typed forecast:, else the plan's own minutes; an unapproved plan, a run with no task open and a delivered run each say so"
SR_NINE=$((SR_NOW - 21600))
SR_SCALE=wave SR_FORECAST= sr_world guess-plan none
sr_prev 60 wave
SR_AT=$SR_NINE sr_run "$SR_PLAN"
expect_eq "CC1 no forecast: the plan's own 600 minutes from the 3:00 AM approval end it at 1:00 PM, said" "10 h, ends 1:00 PM|yes|11:30 AM" \
  "$(sr_m clock.forecast)|$(sr_d clock.forecast | /usr/bin/grep -q "source: the plan's sized minutes" && echo yes)|$(sr_m close.predicted)"
SR_APPROVED=none sr_world guess-unapproved none
sr_run "$SR_PLAN"
SR_CC2="$(sr_m close.predicted)|$(sr_m clock.forecast)|$(sr_d close.predicted | /usr/bin/grep -c 'basis: no forecast until the plan is approved at Step 3')"
sr_run --line "$SR_PLAN"
expect_eq "CC2 no Step 3 approval: nothing predicted and no forecast end, said; the Patrol's status says it is not forecast" \
  "-|-|1|close not forecast" "$SR_CC2|${OUT##* · }"
sr_world guess-done "6 6 12 12"
for sr_i in 5 6 7 8 9 10 11 12 13 14 15 16 17; do sr_state "T$sr_i" landed; done
sr_run "$SR_PLAN"
expect_eq "CC3 every task landed and the run open: the predicted close is now, nothing left to forecast" "3:00 PM|1|none: no task is open" \
  "$(sr_m close.predicted)|$(sr_d close.predicted | /usr/bin/grep -c 'no task is open')|$(sr_m close.chain)"
SR_APPROVED=none SR_EXTRA=4 sr_world guess-delivered "6 6 12 12"
for sr_i in 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do sr_set "T$sr_i" status landed; done; sr_set T21 status active
sr_ev "ev=approval|key=step3|by=fixture|said=approved|at=2026-10-18T03:00:00Z"
sr_ev "ev=step|n=9|delivered=2026-10-18T15:07Z wave-02-fx 9.9.0 — closed by close-out.sh|at=2026-10-18T15:07:00Z"
sr_run "$SR_PLAN"
expect_eq "CC4 a delivered run with a task still open after the delivery: its close is the delivery, against the forecast end" \
  "running|8:07 AM 2026-10-18|48 h, ends 8:00 PM 2026-10-19|1" \
  "$(sr_f "$(sr_task T21)" state)|$(sr_m close.predicted)|$(sr_m clock.forecast)|$(sr_d close.predicted | /usr/bin/grep -c 'basis: delivered at 8:07 AM 2026-10-18')"
sr_run --line "$SR_PLAN"
expect_eq "CC5 …and the Patrol's status closes at the delivery" "close 8:07 AM 2026-10-18" "${OUT##* · }"
sr_world guess-fast "5 5 5 5"
for sr_i in 1 2 3 4; do sr_set "T$sr_i" size 100; done
sr_launch T1 09:59:00; sr_launch T2 10:29:00; sr_launch T3 10:59:00; sr_launch T4 11:59:00
sr_run "$SR_PLAN"
SR_CC6="$(sr_m close.predicted)"
sr_run --line "$SR_PLAN"
expect_eq "CC6 landed tasks far under their size: the chain scaled down, on the sheet and in the Patrol's status" "3:19 PM|close 3:19 PM" "$SR_CC6|${OUT##* · }"

section "§LINE: --line is the Patrol's status, <k> of <m> tasks · owed: <n> on you · <m> on events · close <time>"
sr_world line "6 6 12 12"
sr_bind
sr_run --line "$SR_PLAN"
expect_eq "L1 the clean world: one line, exit 0" "0|4 of 17 tasks · owed: 0 on you · 0 on events · close 5:30 PM" "$RC|$OUT"
sr_ev "ev=verdict|row=T8|commit=$SR_C1|suite=a.test.sh|result=red|log=/rec/T8.log|at=2026-10-06T14:00:00Z"
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z"
sr_ask_ev "key=gate:abc|sent=-|title=gate act: merge|at=2026-10-06T20:00:00Z"
sr_run --line "$SR_PLAN"
SR_L2="$OUT"
sr_run "$SR_PLAN"
expect_eq "L2 two asks open: owed counts them, the same asks the sheet lists" "4 of 17 tasks · owed: 2 on you · 0 on events · close 5:30 PM|2" \
  "$SR_L2|$(sr_lines ask | /usr/bin/grep -c .)"
SR_FORECAST= sr_world line-none none
sr_run --line "$SR_PLAN"
expect_eq "L3 no landing: the close is the chain at 1×" "0 of 17 tasks · owed: 0 on you · 0 on events · close 5:30 PM" "$OUT"
section "§UNBOUND: --line over a run with no landing record prints its line and nothing on stderr"
sr_b=bash; for sr_c in /opt/homebrew/bin/bash /usr/local/bin/bash; do [ -x "$sr_c" ] && { sr_b="$sr_c"; break; }; done; SR_BASH="$sr_b" sr_run --line "$SR_PLAN"
expect_eq "UB1 no record, under the newest bash here (older bash sets a bare local empty): exit 0, stderr empty, the line L3 read" "0||0 of 17 tasks · owed: 0 on you · 0 on events · close 5:30 PM" "$RC|$ERR|$OUT"

section "§ARGS: the verb's operands"
sr_world args "6 6 12 12"
sr_run --line --line "$SR_PLAN"
expect_eq "A1 --line twice is the usage error (2)" "2" "$RC"
sr_run "$SR_REPO/no/such.plan.md"
expect_eq "A2 a named plan that is no file is refused (2), naming it" \
  "2|1" "$RC|$(printf '%s\n' "$ERR" | /usr/bin/grep -c 'no plan file at')"
sr_run bottom-line 'schedule holds (line 3)' "$SR_PLAN"
expect_eq "A3 a word the verb does not know is the usage error (2), said as unknown" "2|1" "$RC|$(printf '%s\n' "$ERR" | /usr/bin/grep -c 'unknown word')"

section "§SURFACES: the tick prints \`poker: sitrep <the --line output>\` on every tick that decides, byte for byte"
# The tick's worlds are unapproved plans (an approved one FILLs, and S1 pins QUIET), so the close is not forecast.
SR_APPROVED=none sr_tick_world surf "6 6 12 12"
sr_tick
SR_T1="$OUT"
sr_run --line "$SR_PLAN"; SR_L1="$OUT"
expect_eq "S1 the tick exits 0 and its last line is still its decision line" "0|decision=QUIET" \
  "$RC|$(printf '%s\n' "$SR_T1" | tail -1 | /usr/bin/grep -oE 'decision=[A-Z]+')"
expect_eq "S2 …it prints exactly one sitrep line, the Patrol's status byte for byte" "1|poker: sitrep $SR_L1" \
  "$(printf '%s\n' "$SR_T1" | /usr/bin/grep -c '^poker: sitrep ')|$(printf '%s\n' "$SR_T1" | /usr/bin/grep '^poker: sitrep ')"
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z"
SR_AT=$((SR_NOW + 60)) sr_tick
SR_T2="$OUT"
SR_AT=$((SR_NOW + 60)) sr_run --line "$SR_PLAN"
expect_eq "S3 an ask opened: the next tick's sitrep line moves with the Patrol's status" "poker: sitrep $OUT|yes" \
  "$(printf '%s\n' "$SR_T2" | /usr/bin/grep '^poker: sitrep ')|$([ "$OUT" != "$SR_L1" ] && echo yes)"
SR_AT=$((SR_NOW + 120)) sr_tick
expect_contains "S4 an unchanged tick (nothing decided moved) still takes the unchanged path" "poker: unchanged since " "$OUT"

section "§REST: the watcher's rest and the status line's waits-on-you agree: it rests only while the line says every open ask is on you"
# The pass is the shipped `tick --watch`; its rest code is read from lib/patrol.sh, its one home.
SR_REST="$(bash -c '. "$1/patrol.sh" >/dev/null 2>&1 && printf %s "${WATCH_RC_REST:-}"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib")"
sr_pass() { sr_poke tick --watch > "$TMPROOT/pass.out" 2> "$TMPROOT/pass.err"; RC=$?; }
sr_owed_of() { printf '%s\n' "$1" | /usr/bin/grep -oE 'owed: [0-9]+ on you · [0-9]+ on events'; }
expect_nonempty "RS0 precondition: the library names the rest code" "$SR_REST"
SR_APPROVED=none sr_tick_world rest "6 6 12 12"
sr_pass; SR_R0="$RC"
sr_run --line "$SR_PLAN"
expect_eq "RS1 no ask open: the line owes nothing on you, and the pass does not rest" "owed: 0 on you · 0 on events|no" \
  "$(sr_owed_of "$OUT")|$([ "$SR_R0" = "$SR_REST" ] && echo yes || echo no)"
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z"
SR_AT=$((SR_NOW + 60)) sr_pass; SR_R1="$RC"
SR_AT=$((SR_NOW + 60)) sr_run --line "$SR_PLAN"
expect_eq "RS2 one ask open on the person: the line says one on you and none on events, and the pass rests" \
  "owed: 1 on you · 0 on events|$SR_REST" "$(sr_owed_of "$OUT")|$SR_R1"
sr_ask_ev "key=waive:Q1|sent=-|title=waiver: Q1|at=2026-10-06T20:01:00Z"
sr_ask_ev "key=waive:Q1|answer=no|event=-|at=2026-10-06T20:02:00Z"
SR_AT=$((SR_NOW + 120)) sr_pass; SR_R2="$RC"
SR_AT=$((SR_NOW + 120)) sr_run --line "$SR_PLAN"
expect_eq "RS3 a waiver answered no waits on its review's run: the line counts it on events, and the pass does not rest" \
  "owed: 1 on you · 1 on events|no" "$(sr_owed_of "$OUT")|$([ "$SR_R2" = "$SR_REST" ] && echo yes || echo no)"

finish
