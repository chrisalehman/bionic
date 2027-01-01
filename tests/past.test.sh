#!/bin/bash
# tests/past.test.sh — payload/scripts/lib/past.sh, the one reader of what past runs took.
#   §NO-RECORD  a project with no closed run is told the estimate is the plan's own, and no figure is given.
#   §RUNS       the closed runs, by when each ended: a delivered one and one ended by hand alike; an open, a reopened
#               or a planless one is none.
#   §ONE-TIME   a task's real minutes, by one rule for a past run and for the run the sheet reports.
# Fixture fidelity: tests/fixtures/run-2.15.0 is the 2.15.0 release's own log and plan, a run ended by hand. Its log
# holds every line of the kinds an account of time reads, less the fields of free text; its plan holds the header and
# the tasks table. People read `A Person`, session and turn ids are numbered, and personal paths read `/frozen/...`,
# as in the 2.9.0 copy (tests/lib/frozen-run.sh). The small logs are written in the line form lib/log.sh appends.
# Usage: bash tests/past.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

LIB="$BIONIC_SCRIPTS_DIR/payload/scripts/lib"
FIX="$BIONIC_SCRIPTS_DIR/tests/fixtures/run-2.15.0"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" CLAUDE_CONFIG_DIR="$TMP/config" BIONIC_GATE_DIR="$TMP/gate" TZ=UTC0
mkdir -p "$HOME"

past() { bash -c '. "$1/past.sh" && shift && "$@"' _ "$LIB" "$@"; }   # <function> <arg>... -> its answer
project() { mkdir -p "$TMP/$1/.bionic/docs/plans/epic-x" && git -C "$TMP/$1" init -q && printf '%s/%s' "$TMP" "$1"; }
# run_of <root> <run> <log line, `<event>|<fields>|<hh:mm>`>... -> its log, and its plan of five tasks sized 10 to 50
run_of() {
  local r="$1/.bionic/docs" w="$2" l n; shift 2
  mkdir -p "$r/record/$w"
  { printf -- '---\nwave: %s\n---\n\n## Tasks\n\n| id | step | kind | task | deps | size |\n|---|---|---|---|---|---|\n' "$w"
    for n in 1 2 3 4 5; do printf '| T%d | 4 | build | a task | — | %d0 min |\n' "$n" "$n"; done; } > "$r/plans/epic-x/$w.plan.md"
  for l in "$@"; do printf 'run/v1|ev=%s|at=2026-12-01T%s:00Z\n' "${l%|*}" "${l##*|}"; done > "$r/record/$w/run.log"
}

section "§NO-RECORD: with no closed run the reader says the estimate is the plan's own, and gives no figure"
# fails-when: an empty record is read as a factor of 0 or 1, or as nothing, without saying so.
NR="$(project none)"
NR_SAID="the plan's own estimate: no closed run is on record"
expect_eq "NR.1 a project with no run says so and exits 0" "$NR_SAID|0" "$(past past_runs "$NR")|$?"
run_of "$NR" wave-open 'step|n=4|09:00' 'dispatch|row=T1|name=T1|09:10'
expect_eq "NR.2 …and so does one whose only run is open" "$NR_SAID|0" "$(past past_runs "$NR")|$?"
run_of "$NR" wave-done 'step|n=9|delivered=x|10:00'
expect_eq "NR.3 …and the first closed run takes its place" "wave-done.plan.md	1796119200" "$(past past_runs "$NR" | sed 's|.*/||')"

section "§RUNS: a delivered run and one ended by hand both have an end, and each closed run is listed by it"
# fails-when: the end is read from the delivery alone, so a run ended by hand has none (RN.1); a reopened run or one
# still at its last step reads closed (RN.2); a run ended by hand is told as delivered (RN.3); the reader handed the end's
# events fills a command's hold through itself and never ends (RN.5).
RN="$(project runs)"; RN_P="$RN/.bionic/docs/plans/epic-x"
run_of "$RN" wave-a 'step|n=9|delivered=x|14:00'
run_of "$RN" wave-b 'step|n=4|09:00' 'abandon|by=s1|11:00'
run_of "$RN" wave-c 'abandon|by=s1|11:00' 'cancel|of=abandon|by=s1|12:00'
run_of "$RN" wave-d 'step|n=9|delivered=no|13:00'
run_of "$RN" wave-e 'abandon|by=s1|10:00'; rm "$RN_P/wave-e.plan.md"
run_of "$RN" wave-f 'step|n=9|delivered=no|11:30' 'step|n=9|delivered=x|12:00'
expect_eq "RN.1 the closed runs, first ended first: the one ended by hand, the two delivered" \
  "wave-b.plan.md 1796122800 wave-f.plan.md 1796126400 wave-a.plan.md 1796133600" "$(past past_runs "$RN" | sed 's|.*/||' | tr '\t\n' '  ' | sed 's/ $//')"
expect_eq "RN.2 a reopened run and one not delivered at its last step have no end" "|0 |0" \
  "$(past past_end "$RN_P/wave-c.plan.md")|$? $(past past_end "$RN_P/wave-d.plan.md")|$?"
expect_eq "RN.3 asked for the delivery alone, a delivered run gives it and one ended by hand gives nothing" "1796133600|" \
  "$(past past_end "$RN_P/wave-a.plan.md" delivered)|$(past past_end "$RN_P/wave-b.plan.md" delivered)"
# A command that holds its reads fills the hold through the same reader, so an end asked first must not ask itself. The
# group is killed at the alarm, or a reader that does would go on starting shells.
held() { perl -e 'setpgrp; $SIG{ALRM} = sub { kill 9, -$$ }; alarm 30; exit(system(@ARGV) >> 8)' bash -c '. "$1/proof.sh"; . "$1/past.sh"; proof_hold_begin; past_end "$2"; proof_hold_end' _ "$LIB" "$1"; }
expect_eq "RN.5 asked first inside a held command, with nothing yet read into the hold, it answers the same" "1796122800" "$(held "$RN_P/wave-b.plan.md" 2>/dev/null)"
expect_eq "RN.4 a file that is no run's plan is unread, exit 2" "|2" "$(past past_end "$TMP/none.md")|$?"

section "§ONE-TIME: a task's real minutes are its dispatch spans to its first landing, for a past run and the sheet's own"
# fails-when: the gap after a cancelled dispatch counts (OT.1 T1); a late cancel of a replaced agent ends the one at
# work (T2); a second landing adds to the first (T3); a task never launched reads as 0 minutes (T4); the sheet times the
# run it reports by its rosters again (OT.4), or its figures or its end are not the reader's (OT.5, OT.6).
OT="$(project tasks)"
run_of "$OT" wave-t 'dispatch|row=T1|name=T1|09:00' 'cancel|of=dispatch|row=T1|name=T1|09:10' 'dispatch|row=T1|name=T1|09:30' \
  'dispatch|row=T2|name=T2|09:30' 'dispatch|row=T2|name=T2-r2|09:40' 'cancel|of=dispatch|row=T2|name=T2|09:45' \
  'published|row=T1|commit=a|09:50' 'published|row=T2|commit=b|09:50' 'dispatch|row=T3|name=T3|09:50' 'published|row=T3|commit=c|10:10' \
  'dispatch|row=T3|name=T3|10:20' 'published|row=T3|commit=d|10:40' 'published|row=T4|commit=e|10:50' 'dispatch|row=T5|name=T5|10:50'
expect_eq "OT.1 each landed task that was launched, its planned minutes and its real ones, and no other" \
  "T1 10 30.00,T2 20 20.00,T3 30 20.00" "$(past past_tasks "$OT/.bionic/docs/plans/epic-x/wave-t.plan.md" | tr '\t\n' ' ,' | sed 's/,$//')"
FZ="$(project frozen)"; FZ_W=wave-66-asked-first-only-yours
mkdir -p "$FZ/.bionic/docs/record/$FZ_W" && cp -R "$FIX/bionic/docs/plans" "$FZ/.bionic/docs/" && cp "$FIX/run.log" "$FZ/.bionic/docs/record/$FZ_W/run.log"
FZ_P="$FZ/.bionic/docs/plans/epic-23-bionic-tech-debt/$FZ_W.plan.md"
expect_eq "OT.2 the 2.15.0 run: 87 tasks, 9,110 minutes planned against 14,294 real" "87 9110 14294" \
  "$(past past_tasks "$FZ_P" | awk -F'\t' '{ n++; p += $2; r += $3 } END { printf "%d %d %d", n, p, r + 0.5 }')"
expect_eq "OT.3 …and its end is the minute it was ended by hand" "2026-12-28T04:02:00Z" "$(past epoch_iso "$(past past_end "$FZ_P")")"
sed '/|ev=abandon|/d' "$FIX/run.log" > "$FZ/.bionic/docs/record/$FZ_W/run.log"
expect_eq "OT.4 the sheet of that run while it is open gives the same figures, with no roster on the machine" "87 tasks, 14294 min against 9110 sized min" \
  "$(BIONIC_NOW_EPOCH=1798430400 bash "$BIONIC_HOOKS_DIR/session-poker.sh" sitrep "$FZ_P" 2>&1 | sed -n 's/^work\.task-time: \([^;—]*[^;— ]\).*/\1/p')"
FZ_L="$FZ/.bionic/docs/record/$FZ_W/run.log"; sed '/^run\/v1|ev=published|/{/|row=T1[0-9]\(|.*\)*$/d;}' "$FZ_L" > "$TMP/fz.log" && cp "$TMP/fz.log" "$FZ_L"
OT_R="$(past past_tasks "$FZ_P" | awk -F'\t' '{ n++; p += $2; r += $3 } END { printf "%d tasks, %d min against %d sized min", n, r + 0.5, p }')"
expect_eq "OT.5 with landings taken out of its log, the sheet's figures move with the reader's" "$OT_R moved" \
  "$(BIONIC_NOW_EPOCH=1798430400 bash "$BIONIC_HOOKS_DIR/session-poker.sh" sitrep "$FZ_P" 2>&1 | sed -n 's/^work\.task-time: \([^;—]*[^;— ]\).*/\1/p') $([ "${OT_R%% *}" -lt 87 ] && echo moved)"
ot_end() { bash "$BIONIC_HOOKS_DIR/session-poker.sh" landing-report --hand-holds "$FZ_P" 2>&1 | sed -n 's/^hand-holds window: .* · until \([^ ]*\) .*/\1/p'; }
OT_O="$(ot_end)"; printf 'run/v1|ev=step|n=9|delivered=x|at=2026-12-28T05:00:00Z\n' >> "$FZ_L"
expect_eq "OT.6 the report's window runs to now while the run is open, and to the reader's end once it is delivered" \
  "now:|$(past epoch_iso "$(past past_end "$FZ_P" delivered)" | sed 's/:00Z$/Z/')" "$OT_O|$(ot_end)"

finish
