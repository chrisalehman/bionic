#!/bin/bash
# tests/charter.test.sh — hooks/poker/charter.sh, the verbs a charter rests on.
#   §ACCOUNT       `account` over a small log holding every kind of event it reads: twelve lines, each naming its events
#                  and how many there were; with the events gone, `not recorded` and never 0.
#   §ACCOUNT-2-15  the same over the 2.15.0 release's own log and plan, a run ended by hand, with no roster and no
#                  transcript on the machine.
#   §WHICH-RUN     the run it takes: the plan named, else the bound run, else the last closed one; an unread log refused.
# Fixture fidelity: tests/fixtures/run-2.15.0 is the frozen copy tests/past.test.sh describes. The small logs are written
# in the line form lib/log.sh appends; the `wake` lines are in the form the watcher's record is declared in.
# Usage: bash tests/charter.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

FIX="$BIONIC_SCRIPTS_DIR/tests/fixtures/run-2.15.0"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" CLAUDE_CONFIG_DIR="$TMP/config" BIONIC_GATE_DIR="$TMP/gate" TZ=UTC0 BIONIC_NOW_EPOCH=1796169600
unset CLAUDE_CODE_SESSION_ID CLAUDE_PROJECT_DIR
mkdir -p "$HOME"

KEYS="run.hours rework.returns rework.hours review.to-last-fix whole-runs tests.waiting tasks.real-against-planned person.rounds person.decisions wakes turn-ends.late money.asks"
project() { mkdir -p "$TMP/$1/.bionic/docs/plans/epic-x" "$TMP/$1/.bionic/tmp" && git -C "$TMP/$1" init -q && printf '%s/%s' "$TMP" "$1"; }
plan_of() { printf '%s/.bionic/docs/plans/epic-x/%s.plan.md' "$1" "$2"; }   # <root> <run>
# run_of <root> <run> <log line, `<event>|<fields>|<hh:mm>`>... -> its log, and its plan of three tasks sized 10 to 30
run_of() {
  local r="$1/.bionic/docs" w="$2" l n; shift 2
  mkdir -p "$r/record/$w"
  { printf -- '---\ncanonical_sdlc_version: 15\nwave: %s\n---\n\n## Tasks\n\n| id | step | kind | task | deps | size |\n|---|---|---|---|---|---|\n' "$w"
    for n in 1 2 3; do printf '| T%d | 4 | build | a task | — | %d0 min |\n' "$n" "$n"; done; } > "$(plan_of "${r%/.bionic/docs}" "$w")"
  for l in "$@"; do printf 'run/v1|ev=%s|at=2026-12-01T%s:00Z\n' "${l%|*}" "${l##*|}"; done > "$r/record/$w/run.log"
}
account() { ( cd "$1" && shift && bash "$BIONIC_HOOKS_DIR/session-poker.sh" account "$@" 2>"$TMP/err" ); }   # <root> [<plan>]
line() { printf '%s\n' "$OUT" | /usr/bin/grep "^$1: "; }                           # <key> -> its line of the last account
value() { line "$1" | sed -e 's/^[^:]*: //' -e 's/ — .*//'; }                      # <key> -> its figure
from() { line "$1" | sed 's/.* · from: //'; }                                      # <key> -> the events it was counted from

section "§ACCOUNT: twelve figures, each naming the events it was counted from and how many (AC-22.1)"
# fails-when: a key is missing or out of order, or its from: is dropped (AC.1, AC.2); a figure is counted wrong (AC.3 to
# AC.15); an event the log never held reads 0 (AC.16); a run with landings and no return reads not recorded (AC.17).
AC="$(project small)"; AC_T1=1796115600   # 2026-12-01T09:00Z
AC_LOG=( 'approval|key=step3|by=A Person|09:00' 'decision|entry=Δ0|d=D1|verb=put|by=orchestrator|rec=1|09:01' 'ask|key=decide:D1|sent=-|title=x|09:01'
  'decision|entry=Δ1|d=D1|verb=ruled|said=1|by=A Person|09:11' 'ask|key=decide:D1|reply=1|09:11'
  'decision|entry=Δ2|d=D2|verb=put|by=orchestrator|rec=1|09:12' 'decision|entry=Δ3|d=D2|verb=ruled|said=2|by=A Person|09:13'
  'decision|entry=Δ4|d=D3|verb=put|by=orchestrator|rec=2|09:14' 'decision|entry=Δ5|d=D3|verb=ruled|said=a rule|by=orchestrator|09:15'
  'ask|key=approve:amend|sent=-|title=y|09:20' 'ask|key=approve:amend|reply=approved|09:25'
  'dispatch|row=T1|name=T1|09:00' "run|log=a.log|rc=0|agent=T1|asked=$AC_T1|admitted=$((AC_T1 + 1800))|ended=$((AC_T1 + 2400))|09:40"
  'ready|row=T1|name=T1|commit=a1|10:00' 'returned|row=T1|why=lint|10:00' 'ready|row=T1|name=T1|commit=a2|10:30'
  'returned|row=T1|why=conflict|10:30' 'ready|row=T1|name=T1|commit=a3|10:42' 'published|row=T1|commit=b1|kind=queue|10:42'
  'proof|kind=review|head=b1|evidence=record/w/critic.md|question=structure|result=fail|11:00'
  'born|row=T2|reason=review S2 on|finding=record/w/critic.md#1|11:05' 'dispatch|row=T2|name=T2|11:10' 'ready|row=T2|name=T2|commit=a4|11:50'
  'returned|row=T2|why=lint|11:50' 'ready|row=T2|name=T2|commit=a5|11:56' 'published|row=T2|commit=b2|kind=queue|12:30'
  'follow|head=b1|result=red|log=f1.log|red=x.test.sh|secs=600|width=3|12:40' 'follow|head=b2|result=green|log=f2.log|secs=300|width=11|12:50'
  'wake|how=asked|kind=NOT-LANDED|keys=T1|12:51' 'wake|how=handed|kind=NOT-LANDED|keys=T2|12:52' 'wake|how=handed|kind=STALLED|keys=T2|12:53'
  'begin|what=stop|session=s1|turn=t1|12:54' 'stop|session=s1|turn=t1|current=4|secs=a:1|12:54'
  'begin|what=stop|session=s1|turn=t2|12:55' 'stop|session=s1|turn=t2|current=4|secs=a:9|late=a|12:55'
  'opinion|id=o1|answer=pass|cost=0.25|12:56' 'opinion|id=o2|answer=object|cost=1.5|12:57' 'opinion|id=o3|answer=pass|12:58'
  'step|n=9|delivered=x|13:30' )
run_of "$AC" wave-a "${AC_LOG[@]}"
OUT="$(account "$AC" "$(plan_of "$AC" wave-a)")"; RC=$?
expect_eq "AC.1 it exits 0 and prints the twelve keys, once each, in one order" "0|$KEYS" "$RC|$(printf '%s\n' "$OUT" | sed 's/: .*//' | paste -sd' ' -)"
expect_eq "AC.2 …and each line says what it measures, then its events and their count" "12" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -cE '^[a-z.-]+: [^—]+ — [^·]+ · from: [0-9]+ [a-z][^·]*$')"
expect_eq "AC.3 the hours from the plan's approval to the delivery" "4.5 h|1 approval, 1 step" "$(value run.hours)|$(from run.hours)"
expect_eq "AC.4 the returns by cause, the commonest first" "3: lint 2, conflict 1|3 returned, 5 ready" "$(value rework.returns)|$(from rework.returns)"
expect_eq "AC.5 the hours of rework, a task sent back for two causes under both" \
  "0.8 h: lint and conflict 0.7, lint 0.1|3 returned, 5 ready, 2 published" "$(value rework.hours)|$(from rework.hours)"
expect_eq "AC.6 the hours from the first review to the last fix that landed" "1.5 h|1 proof kind=review, 1 published" \
  "$(value review.to-last-fix)|$(from review.to-last-fix)"
expect_eq "AC.7 the whole runs, their minutes and how many files ran at a time" "2: 1 green, 1 red; 15 min, 10 at width 3, 5 at width 11|2 follow" \
  "$(value whole-runs)|$(from whole-runs)"
expect_eq "AC.8 the tasks' waits for a test, and its words say they are added up" "0.5 h over 1 task|1 run, 2 dispatch|1" \
  "$(value tests.waiting)|$(from tests.waiting)|$(line tests.waiting | /usr/bin/grep -c 'added up task by task, not hours of the clock')"
expect_eq "AC.9 the tasks' real minutes against their planned ones" "2 tasks, 182 min against 30 planned (6.07)|2 dispatch, 0 cancel of=dispatch, 2 published" \
  "$(value tasks.real-against-planned)|$(from tasks.real-against-planned)"
expect_eq "AC.10 the person's rounds by kind, and their minutes" "2: decide 1, approve 1; 15 min|4 ask" "$(value person.rounds)|$(from person.rounds)"
expect_eq "AC.11 the decisions, by how each was answered" "3: as recommended 1, another answer 1, the orchestrator's own 1|6 decision" \
  "$(value person.decisions)|$(from person.decisions)"
expect_eq "AC.12 the wakes by kind, and how each was made" "3: NOT-LANDED 2, STALLED 1; handed 2, asked 1|3 wake" "$(value wakes)|$(from wakes)"
expect_eq "AC.13 the turn ends out of time" "1 of 2 (50%)|2 begin what=stop, 2 stop, 0 hand what=turn-end-unjudged" "$(value turn-ends.late)|$(from turn-ends.late)"
expect_eq "AC.14 the dollars, and the asks that carry none" "1.75 dollars, 2 of 3 asks with a cost|3 opinion" "$(value money.asks)|$(from money.asks)"
sed '$d' "$AC/.bionic/docs/record/wave-a/run.log" > "$TMP/open" && cp "$TMP/open" "$AC/.bionic/docs/record/wave-a/run.log"
OUT="$(BIONIC_NOW_EPOCH=$((AC_T1 + 18000)) account "$AC" "$(plan_of "$AC" wave-a)")"
expect_eq "AC.15 an open run is counted to now, and says so" "5.0 h so far|1 approval" "$(value run.hours)|$(from run.hours)"
run_of "$AC" wave-bare 'bind|session=s1|09:00'
OUT="$(account "$AC" "$(plan_of "$AC" wave-bare)")"; RC=$?
expect_eq "AC.16 with none of the events in the log, every figure is not recorded, and none reads 0" "0|$KEYS|" \
  "$RC|$(printf '%s\n' "$OUT" | sed -n 's/: not recorded — .* · from: 0 [a-z].*$//p' | paste -sd' ' -)|$(printf '%s\n' "$OUT" | /usr/bin/grep -v ': not recorded — ' || true)"
sed '/^## Tasks/,$d' "$(plan_of "$AC" wave-bare)" > "$TMP/bare" && cp "$TMP/bare" "$(plan_of "$AC" wave-bare)"
OUT="$(account "$AC" "$(plan_of "$AC" wave-bare)")"; RC=$?
expect_eq "AC.16b …and a plan with no table of tasks is accounted for the same way" "0|12" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c ': not recorded — ')"
run_of "$AC" wave-clean 'approval|key=step3|by=A Person|09:00' 'dispatch|row=T1|name=T1|09:00' 'ready|row=T1|name=T1|commit=a1|10:00' \
  'published|row=T1|commit=b1|kind=queue|10:01' 'proof|kind=review|head=b1|evidence=record/w/critic.md|question=structure|result=pass|10:30' \
  'follow|head=b1|result=green|log=f1.log|10:40'
OUT="$(account "$AC" "$(plan_of "$AC" wave-clean)")"
expect_eq "AC.17 a run whose landings were none of them sent back had 0 returns, and its landings prove it" \
  "0|0 returned, 1 ready|0.0 h|0 returned, 1 ready, 1 published" "$(value rework.returns)|$(from rework.returns)|$(value rework.hours)|$(from rework.hours)"
expect_eq "AC.18 …no fix followed its review, and a whole run with no length says that alone" \
  "no fix landed|1: 1 green; length not recorded" "$(value review.to-last-fix)|$(value whole-runs)"

section "§ACCOUNT-2-15: a run ended by hand is counted from its log and plan alone (AC-22.2)"
# fails-when: the end is read from the delivery alone, so a run ended by hand has none (AF.1); the returns or the tasks
# are counted by another rule than the log's own (AF.2, AF.3); a roster or a transcript is asked for (AF.4).
AF="$(project frozen)"; AF_W=wave-66-asked-first-only-yours
mkdir -p "$AF/.bionic/docs/record/$AF_W" && cp -R "$FIX/bionic/docs/plans" "$AF/.bionic/docs/" && cp "$FIX/run.log" "$AF/.bionic/docs/record/$AF_W/run.log"
OUT="$(account "$AF" "$AF/.bionic/docs/plans/epic-23-bionic-tech-debt/$AF_W.plan.md")"; RC=$?
expect_eq "AF.1 97.8 hours from the plan's approval to the end by hand" "0|97.8 h|1 approval, 1 abandon" "$RC|$(value run.hours)|$(from run.hours)"
expect_eq "AF.2 22 returns: 11, 6, 3 and 2" "22: lint 11, refused 6, conflict 3, built 2|22 returned, 107 ready" "$(value rework.returns)|$(from rework.returns)"
expect_eq "AF.3 9,110 planned minutes against 14,294" "87 tasks, 14294 min against 9110 planned (1.57)" "$(value tasks.real-against-planned)"
expect_eq "AF.4 with no roster and no transcript on the machine, two figures alone have nothing to read: the wakes, and the whole runs' length" \
  "|wakes|9: 6 green, 3 red; length not recorded" \
  "$(find "$AF" "$HOME" "$CLAUDE_CONFIG_DIR" \( -name 'roster-*' -o -name '*.jsonl' \) 2>/dev/null)|$(printf '%s\n' "$OUT" | sed -n 's/: not recorded — .*//p' | paste -sd' ' -)|$(value whole-runs)"
expect_eq "AF.5 the counts the reader of the log already keeps are the ones printed" "66: approve 30, decide 33, waive 3; 3109 min|286 of 853 (34%)" \
  "$(value person.rounds)|$(value turn-ends.late)"
expect_eq "AF.6 the hours of rework by cause add up to their total, and the total to the landing report's" "yes" \
  "$( { value rework.hours; cd "$AF" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" landing-report --rows "$AF/.bionic/docs/plans/epic-23-bionic-tech-debt/$AF_W.plan.md" 2>/dev/null; } | awk '
    NR == 1 { t = $1 + 0; sub(/^[^:]*: /, ""); n = split($0, c, ", "); for (i = 1; i <= n; i++) { sub(/^.* /, "", c[i]); s += c[i] }; next }
    $2 == "queue" { for (i = 3; i <= NF; i++) if (index($i, "rework=") == 1) r += substr($i, 8) }
    END { r /= 60; print (t > 1 && s - t < 0.4 && t - s < 0.4 && r - t < 0.06 && t - r < 0.06) ? "yes" : "no: " t " by cause " s " rows " r }')"

section "§WHICH-RUN: the plan named, else the bound run, else the last closed one"
# fails-when: a session bound to no run is refused (WR.1); the bound run is passed over for a closed one (WR.2); a log that
# cannot be read gives figures (WR.4), or a project with no run at all an account of nothing (WR.3).
WR="$(project which)"
run_of "$WR" wave-old 'approval|key=step3|by=A Person|09:00' 'step|n=9|delivered=x|10:00'
run_of "$WR" wave-new 'approval|key=step3|by=A Person|09:00' 'abandon|by=s1|12:00'
run_of "$WR" wave-open 'approval|key=step3|by=A Person|09:00' 'step|n=4|09:30'
OUT="$(account "$WR")"; RC=$?
expect_eq "WR.1 with no plan named and no run bound, the last closed run, by name" "0|3.0 h|1" "$RC|$(value run.hours)|$(/usr/bin/grep -c 'wave-new' "$TMP/err")"
WR_SID=5f0c0000-0000-4000-8000-000000000022
expect_true "WR.2-pre the session is bound to the open run" bash -c '. "$1/run.sh" && . "$1/binding.sh" && bind_plan "$2" "$3" "$4"' _ \
  "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$WR" "$WR_SID" "$(plan_of "$WR" wave-open)"
OUT="$(CLAUDE_CODE_SESSION_ID="$WR_SID" account "$WR")"; RC=$?
expect_eq "WR.2 …the bound run where the session has one" "0|15.0 h so far|1" "$RC|$(value run.hours)|$(/usr/bin/grep -c 'wave-open' "$TMP/err")"
printf 'run/v1|ev=abandon|by=s1|at=2026-12-01T11:00:00Z\n' >> "$WR/.bionic/docs/record/wave-open/run.log"
OUT="$(CLAUDE_CODE_SESSION_ID="$WR_SID" account "$WR")"; RC=$?
expect_eq "WR.2b …and still that one once it is closed, though another closed after it" "0|2.0 h|1" "$RC|$(value run.hours)|$(/usr/bin/grep -c 'wave-open' "$TMP/err")"
NR="$(project none)"
OUT="$(account "$NR")"; RC=$?
expect_eq "WR.3 a project with no closed run is refused in words, exit 2, and prints no figure" "2||1" "$RC|$OUT|$(/usr/bin/grep -c 'REFUSED — .*no closed run' "$TMP/err")"
rm "$WR/.bionic/docs/record/wave-old/run.log"
OUT="$(account "$WR" "$(plan_of "$WR" wave-old)")"; RC=$?
expect_eq "WR.4 a plan with no log is refused by name, exit 2, and prints no figure" "2||1" "$RC|$OUT|$(/usr/bin/grep -c 'REFUSED — .*wave-old' "$TMP/err")"
chmod 000 "$WR/.bionic/docs/record/wave-open/run.log"
OUT="$(account "$WR" "$(plan_of "$WR" wave-open)")"; RC=$?
chmod 600 "$WR/.bionic/docs/record/wave-open/run.log"
expect_eq "WR.4b a log that is there and cannot be read is refused, exit 2, and prints no figure" "2||1" "$RC|$OUT|$(/usr/bin/grep -c 'could not be read\|cannot be read\|unread' "$TMP/err")"
OUT="$(account "$WR" "$(plan_of "$WR" wave-new)" another)"; RC=$?
expect_eq "WR.5 a second plan is the usage error" "2|" "$RC|$OUT"

finish
