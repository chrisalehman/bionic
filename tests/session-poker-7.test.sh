#!/bin/bash
# Tests for hooks/session-poker.sh — shard 7, the second part of shard 5: §STANDING, §ACT-USAGE, §AGAIN-ASK,
# §STANDING-APPROVAL, §RULING-LISTED, §INSTRUCT-SIGNED, §STANDING-CONTROL, §ACTIVE, §STATE, §CYCLE, §PACE, §CLOSE-LINE, §CHAIN-LINEAR, §PAGES-STOP, §PAGES-FRAME, §PAGES-FACTS, §DOCUMENT-SENT, §NO-REPEAT, §QUEUE-STATUS, §DIAGNOSE,
# §LOOP-STOP. Its setup is tests/session-poker-5.prelude.sh, shared with session-poker-5.test.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/session-poker-5.prelude.sh"
section "§STANDING: instruct records a standing instruction, its words, as one event of the run (REQ-6 AC-6.1)"
# fails-when: the verb writes its event with other words, or writes none, or numbers a second one I1; a disposal still
# takes a decision by --by; words holding a bar are refused.
RST="$(make_repo standing)"; STG_P="$(s34_plan "$RST" 4)"
ST_LOG="$(run_log "$STG_P")"
st_ev() { /usr/bin/grep -c '|ev=instruct|' "$ST_LOG" 2>/dev/null; }
poke "$RST" instruct; ST_Q="$RC|$(st_ev)"
expect_eq "ST-0 instruct with no words is its usage error (exit 2): no instruct event" "2|0" "$ST_Q"
poke "$RST" instruct push as the named account only
expect_eq "ST-1 the words passed are given (exit 0): one instruct event, I1, carrying them" "0|1" \
  "$RC|$(/usr/bin/grep -c '|ev=instruct|act=given|id=I1|said=push as the named account only|' "$ST_LOG")"
poke "$RST" instruct 'keep each reply under ten lines'
expect_eq "ST-3 a second instruction is I2, beside I1 (exit 0)" "0|2|1" \
  "$RC|$(st_ev)|$(/usr/bin/grep -c '|ev=instruct|act=given|id=I2|said=keep each reply under ten lines|' "$ST_LOG")"
poke "$RST" instruct dispose I2 file --by D2
expect_eq "ST-5 a disposal takes no --by (exit 2)" "2" "$RC"
poke "$RST" instruct 'go on | stop'
expect_eq "ST-8 instruct takes words holding a bar, as ¦" "0|1" "$RC|$(grep -c '|id=I3|said=go on ¦ stop|' "$ST_LOG")"

section "§ACT-USAGE: an act passed words it takes none of is its usage error"
# fails-when: end, instruct lift or check-from takes words it does not read, so a sentence passed after it is not refused.
RCY="$(made_repo act-usage)"; s34_plan "$RCY" 4 >/dev/null; git -C "$RCY" branch wave/01-fixture
CY_U=""; for a in 'end words' 'instruct lift I1 words'; do
  # shellcheck disable=SC2086  # each case's words split as the verb's operands
  poke "$RCY" $a; CY_U="$CY_U$RC "; done
poke "$RCY" check-from 'the person said so'; CY_U="$CY_U$RC "
expect_eq "CY-10 an act passed words it takes none of is its usage error (exit 2)" "2 2 2 " "$CY_U"

section "§AGAIN-ASK: a deferral carried a second time is carried again by the requirements' again: line, which the step 1 approval names, and by no ask"
# fails-when: the put passes a twice-carried deferral the requirements leave undisposed, refuses one an again: line
# carries, opens an ask for it, or reads words from the again: line.
RAG="$(make_repo again-ask)"; AGP="$(s34_plan "$RAG" 1)"; AGL="$(run_log "$AGP")"
AGR="$RAG/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md"; mkdir -p "$RAG/.bionic/docs/record/w0"
plan_fixture_twice "$RAG/.bionic/docs/record/w0/continuation.md"
ag_req() { printf '%s\n' '# requirements' '' '## Goal' '' 'A goal.' '' '## Not Doing' '' '- Nothing.' '' \
  '## Requirements and acceptance criteria' '' '### REQ-1 — one' '' 'It holds.' '' 'provenance: user 2026-10-13 "do it"' \
  '- AC-1.1 the criterion. Fails when: it does not hold.' '' '## Inherited deferrals' '' "$1" > "$AGR"; }
ag_card() {  # -> AG_OUT, AG_RC: the faults the Step 1 put refuses on and 1, else its facts and 0
  AG_OUT="$(cd "$RAG" && env CLAUDE_CODE_SESSION_ID="$SID" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && plan_step_faults 1 "$2"' _ "$SP_SCR/lib" "$AGP" 2>&1)"
  [ -n "$AG_OUT" ] && { AG_RC=1; return; }
  AG_OUT="$(cd "$RAG" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$SP_SCR/reader.sh" "$AGP" facts step1 2>&1)"; AG_RC=$?; }
ag_req ''; ag_card
expect_eq "AG-1 the twice-carried deferral left undisposed: the put refuses, naming the again: line that carries it" \
  "1|1" "$AG_RC|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -c 'carry it again (again: r/n.md#q-1)')"
ag_req 'again: r/n.md#q-1'; ag_card
expect_eq "AG-2 the again: line carries it: the put passes, its facts counting it carried again" "0|1" \
  "$AG_RC|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -cx 'inherited again: 1')"
[ "$AG_RC" = 0 ] || printf '%s\n' "$AG_OUT" | tail -3
ag_req 'again: r/n.md#q-1 said="carry it"'; ag_card
expect_eq "AG-4 an again: line holding words is no line of the shape: refused, naming it as no disposal" "1|1|1" \
  "$AG_RC|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -c 'again: r/n.md#q-1 said=')|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -c 'a disposal names a deferral')"

section "§STANDING-APPROVAL: an early yes is asked, recorded on the person's answer and lifted on it; a closed run's stands in no next run (REQ-2)"
# fails-when: the approval written with no scope or cover (SA1c); every log read (SA5b); owed_standing answering with the kept state unusable,
# or a key used twice listed twice. What an early yes covers is session-poker-3.test.sh §EARLY-YES.
SAR="$(make_repo standing-approval)"; SAP="$(s34_plan "$SAR" 4)"; SAL="$(run_log "$SAP")"
ta_put "$SAP" "| T6 | 4 | build | deploy the web | approval:deploy-web | 30 | REQ-1 | web.sh | — |
| T7 | 4 | build | deploy the database | approval:deploy-db | 30 | REQ-1 | db.sh | — |"
sa_n() { /usr/bin/grep -c "$1" "$SAL"; }
sa_reg() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_standing "$2"' _ "$SP_SCR/lib" "$1" | cut -f1,2${2:+,$2} | sed 's/@[0-9-]*//g' | tr '\t\n' ' ;'; }
sa_put() { BIONIC_NOW_EPOCH=1767261720 poke "$SAR" standing "$@"; }
sa_ap() { poke "$SAR" approve "standing.$1"; }
sa_put give 'approval:deploy-web'
expect_eq "SA1 give asks, naming the approval and its task" "0|1" "$RC|$(sa_n '|key=approve:standing.1|.*|prompt=[^|]*approval deploy-web, which T6 waits on')"
sa_ap 1
expect_eq "SA1c approve standing.1, with no message to read, records it with its scope and what it covers" "0|1|standing.1 approval:deploy-web;" \
  "$RC|$(sa_n '|key=standing.1|by='"$GIT_AUTHOR_NAME"'|scope=approval:deploy-web|covers=deploy-web:T6:[0-9.]*|v=')|$(sa_reg "$SAP")"
sa_put give 'approval:deploy-db'; sa_ap 2; sa_put lift 1; SA_L="$RC|$(sa_reg "$SAP")"
sa_ap 1
expect_eq "SA5 lift asks; the reply ends it" "0|standing.1 approval:deploy-web;standing.2 approval:deploy-db;|0|1|standing.2 approval:deploy-db;" \
  "$SA_L|$RC|$(sa_n '|key=standing.1|by='"$GIT_AUTHOR_NAME"'|lifted=1|')|$(sa_reg "$SAP")"
bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" OWED_SID="$4" owed_open approve:deploy-web t r' _ "$SP_SCR/lib" "$SAR" "$SAP" "$SID"
printf 'run/v1|ev=abandon|at=2026-12-01T00:00:00Z\n' >> "$SAL"; SAB="${SAP%/*}/wave-02-fixture.plan.md"; sed 's/wave-01/wave-02/g' "$SAP" > "$SAB"
SA2="$(run_log "$SAB")"; mkdir -p "${SA2%/*}"; printf 'run/v1|ev=step|n=4|at=2026-12-02T00:00:00Z\n' > "$SA2"
expect_eq "SA5b its kind is asked once lifted; a closed run's stands in no next run" "1||standing.2 approval:deploy-db;" \
  "$(sa_n '|ev=ask|key=approve:deploy-web|')|$(sa_reg "$SAB")|$(sa_reg "$SAP")"
SAL="$SA2"; printf 'run/v1|ev=approval|key=standing.1|scope=approval:*|at=2026-12-02T00:00:00Z\n' >> "$SAL"
RUN_LOG="$SAL" bash -c '. "$1/log.sh" && log_append approval key=deploy-web by=standing.1 said=y' _ "$SP_SCR/lib"
sa_rc() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_standing "$2" | grep -c "^standing\."; echo "rc=${PIPESTATUS[0]}"' _ "${SA_LIB:-$SP_SCR/lib}" "$1" | paste -sd' ' -; }
# A copy of the library whose reader of the log fails stands in for a log that cannot be read.
SA_CL="$SAR/lib-unread"; cp -R "$SP_SCR/lib" "$SA_CL"; printf '\nreader_lines() { return 3; }\n' >> "$SA_CL/reader.sh"
expect_eq "SA-UNTOLD owed_standing answers the standing approval from the log; the log unread, nothing and exit 2" \
  "1 rc=0|0 rc=2" "$(sa_rc "$SAB")|$(SA_LIB="$SA_CL" sa_rc "$SAB")"

section "§RULING-LISTED: a ruling is recorded once and listed in the words given, with the giver and the time, until it is lifted (REQ-12 AC-12.1)"
# fails-when: the words are altered, the giver or the time is missing, a lifted ruling is listed or its number used again.
RLR="$(make_repo ruling)"; RLL="$(run_log "$(s34_plan "$RLR" 4)")"; RL_W="merge when it's green: \\n & 100% \"yes\" — don't ask"
rl_list() { poke "$RLR" standing; printf '%s' "$RC|$(outg '^standing:' | paste -sd'|' -)"; }
rl_line() { printf 'standing: standing.%s ruling — %s · %s %s' "$1" "$2" "$GIT_AUTHOR_NAME" "$(bash -c '. "$1/time.sh"; time_local "$(iso_epoch "$2")" "%Y-%m-%d %-I:%M %p %Z"' _ "$SP_SCR/lib" "$(sed -n "s/.*|key=standing.$1|.*|at=\([^|]*\).*/\1/p" "$RLL" | head -1)")"; }
poke "$RLR" standing rule ' '; expect_eq "RL-0 a ruling of no words is a usage error, and none is listed" "2|0|" "$RC|$(rl_list)"
poke "$RLR" standing rule "$RL_W"; RL_A="$RC|$(outg -c 'Ask them')"; poke "$RLR" standing rule 'tag it too'
expect_eq "RL-1 AC-12.1 each is recorded with no question and listed in its words, with who gave it and when" \
  "0|0|0|$(rl_line 1 "$RL_W")|$(rl_line 2 'tag it too')" "$RL_A|$(rl_list)"
poke "$RLR" standing lift 2; expect_eq "RL-2 the lift's question shows the words" "1" "$(outg -c 'lift standing.2.*tag it too')"
poke "$RLR" approve standing.2; RL_A="$(rl_list)"; poke "$RLR" standing rule 'a third'
expect_eq "RL-3 a lifted ruling is not listed, and no number is used twice" "0|$(rl_line 1 "$RL_W")|0|$(rl_line 1 "$RL_W")|$(rl_line 3 'a third')" "$RL_A|$(rl_list)"

section "§INSTRUCT-SIGNED: the orchestrator signs an instruction the person did not give, and it makes no task one they ordered (REQ-12 AC-12.6)"
# fails-when: an instruction, its lift or its file home is signed with the git user's name unasked, or the orchestrator's orders a task.
ISR="$(make_repo signed)"; ISP="$(s34_plan "$ISR" 4)"; ISL="$(run_log "$ISP")"
is_by() { /usr/bin/grep -F "|ev=instruct|act=$1|id=$2|" "$ISL" | sed 's/.*|by=\([^|]*\)|.*/\1/'; }
poke "$ISR" instruct 'land T1'; poke "$ISR" instruct 'land T2' --starter person; poke "$ISR" instruct 'be brief'
expect_eq "IS-1 AC-12.6 the orchestrator signs its own, the person theirs, the flag in no words" "orchestrator|$GIT_AUTHOR_NAME|1" \
  "$(is_by given I1)|$(is_by given I2)|$(/usr/bin/grep -c '|id=I2|said=land T2|' "$ISL")"
for a in 1 2; do poke "$ISR" instruct dispose "I$a" mechanism "T$a"; printf 'run/v1|ev=published|row=T%s|commit=c%s|kind=queue|at=2026-12-01T00:00:00Z\n' "$a" "$a" >> "$ISL"; done
expect_eq "IS-2 AC-12.6 only the person's instruction makes its task one they ordered" "c2 T2" \
  "$(bash -c '. "$1/reader.sh"; reader_q_ordered "$2"' _ "$SP_SCR/lib" "$ISP" | tr '\t' ' ')"
poke "$ISR" instruct dispose I3 file; poke "$ISR" instruct lift I3
expect_eq "IS-3 a file home and a lift are signed the same way" "orchestrator|orchestrator" "$(is_by disposed I3)|$(is_by lifted I3)"

section "§STANDING-CONTROL: a control byte in a typed word is recorded as a space, so no typed byte splits the kept state"
# fails-when: log_append passes a control byte through (SA-RS2), or folds it in said= alone (SA-RS2: the waiver's, the
# hand act's, the drop's and the finding's words each hold one).
RS_B=$'\036'; RSR="$(make_repo standing-rs)"; RSP="$(s34_plan "$RSR" 4)"; git -C "$RSR" commit -q --allow-empty -m base >/dev/null 2>&1; git -C "$RSR" branch wave/01-fixture >/dev/null 2>&1; RSL="$(run_log "$RSP")"
RS_LIB="$SP_SCR/lib"
rs_n() { /usr/bin/grep -c "$1" "$RSL" || true; }
rs_dump() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_standing "$2"' _ "$RS_LIB" "$1"; }  # <plan> -> the standing answer, in a fresh process
ta_put "$RSP" '| T6 | 4 | build | deploy the web | approval:deploy-web | 30 | REQ-1 | web.sh | — |'
BIONIC_NOW_EPOCH=1767261720 poke "$RSR" standing give 'approval:deploy-web'
poke "$RSR" approve standing.1
expect_eq "SA-RS the approval exits 0 and is in the log" "0|1" "$RC|$(rs_n '|key=standing.1|by='"$GIT_AUTHOR_NAME"'|scope=approval:deploy-web|covers=[^|]*|')"
expect_eq "SA-RS1 …and it is listed (the extractor reads it)" "standing.1 approval:deploy-web;" \
  "$(rs_dump "$RSP" | tail -n 1 | cut -f1,2 | tr '\t\n' ' ;')"

# SA-RS2: the same for each other typed value the log keeps, each given with 0x1E. Each count of 0x1E stays beside the
# line it read, so the zero is read through an extractor that found the line. The waiver's value is its why.
poke "$RSR" waive adversarial --why "a why${RS_B}with a byte"; RS_W="$RC"; RS_WOUT="$OUT"
poke "$RSR" task-add T5 --drop --why "drop${RS_B}T5"; RS_D="$RC"
bash -c '. "$1/owed.sh" >/dev/null 2>&1; bionic_need line.sh line_hand_event && line_hand_event "$2" amend "$3"' _ "$RS_LIB" "$RSP" "an amend${RS_B}for a reason"; RS_H="$?"
bash -c '. "$1/proof.sh" >/dev/null 2>&1; proof_finding_event "$2" "ref=rec#1" to=defer "title=$3"' _ "$RS_LIB" "$RSP" "A title${RS_B}of a finding"; RS_F="$?"
expect_eq "SA-RS2a each act exits 0: the waiver, the drop, the hand act, the finding" "0 0 0 0" "$RS_W $RS_D $RS_H $RS_F"
[ "$RS_W" = 0 ] || printf '%s\n' "$RS_WOUT" | head -3
expect_eq "SA-RS2b …and each is in the log with a space where the byte was: waiver, drop, hand act, finding" "1 1 1 1" \
  "$(rs_n '|ev=waiver|question=adversarial|.*|why=a why with a byte|') $(rs_n '|ev=drop|row=T5|why=drop T5|') $(rs_n '|what=amend|why=an amend for a reason|') $(rs_n '|ev=finding|ref=rec#1|to=defer|title=A title of a finding|')"
expect_eq "SA-RS2c …and no 0x1E is in the log" "0" "$(rs_n "$RS_B")"

section "§ACTIVE: a row the log holds active, on no roster and its agent gone, is named by the pass as GONE (REQ-9 AC-9.3)"
# fails-when: the tick reads this roster only, so the pass is quiet (AV-1, AV-3); a row a live roster holds is named
# (AV-2); an unreadable plan reads as none (AV-4).
bound 180
RAV="$(make_repo active-orphan)"; new_roster "$RAV"
AV_P="$(wave_plan_at "$RAV" 'epic-99-fixture/wave-01-fixture.plan.md' "-" "| T4 | 4 | build | w | — | — | 60 | REQ-x | a.sh | pending |")"
AV_LOG="$(plan_fixture_log "$AV_P")"; AV_OLD="5f5f5f5f-0000-4000-8000-000000000055"; AV_RF="$(roster_of "$RAV" "$AV_OLD")"
printf 'run/v1|ev=dispatch|row=T4|name=w-old|session=%s|at=2026-10-04T01:00:00Z\n' "$AV_OLD" >> "$AV_LOG"; seal_fixture "$AV_P" "$AV_LOG"
av_pass() { forget_digest "$RAV"; poke "$RAV" tick --watch; AV_N="$RC|$(outg -c '^bionic watch: GONE T4 - ')"; }
av_pass
expect_eq "AV-1 T4 dispatched by an earlier session whose roster is gone: the pass wakes (2), led by GONE T4" "2|1" "$AV_N"
roster_header > "$AV_RF"; roster_row_fixture session="$AV_OLD" name=w-old row=T4 launched_at="$(iso_ago 60)" plan="$AV_P" >> "$AV_RF"
av_pass
expect_eq "AV-2 the row open on that session's roster, its files fresh: no GONE T4" "0" "${AV_N#*|}"
backdate "$AV_RF" 7200; av_pass
expect_eq "AV-3 …its files past the sweep's window, the session dead: GONE T4" "2|1" "$AV_N"
AV_RC=0; bash -c '. "$1/patrol.sh" && patrol_rows_orphan "$2"' _ "$SP_SCR/lib" "$RAV/none.plan.md" || AV_RC=$?
expect_eq "AV-4 the orphan reader over a plan it cannot read exits 2, never none" "2" "$AV_RC"
unbound

section "§STATE: one function gives a task's state; a finished check task waits on proven, said and owed nothing while the follower runs, and owed once, naming the task, the event and the act, when nothing brings it; the situation report reads the wait (REQ-15 AC-15.1, AC-15.2)"
# FIXTURE FIDELITY: the check row made active by a dispatch of an earlier session, as §ACTIVE's; the follower's lock
# held by lib/line.sh's own `_line_take` in a live process; no test command at the head, so no follower can start.
# fails-when: units_state names another state for a row (SS-1); the finished check task, on no roster, is owed as gone
# or not landed while the follower runs (SS-2), a review read while code still moves is owed (SS-2c), or the sheet
# calls the check task building (SS-3); nothing is owed once the
# follower is gone, or the alert names no event or act (SS-4).
bound 180
RSS="$(made_repo task-state)"; new_roster "$RSS"; SS_D=".bionic/docs/record/wave-01-fixture"
SS_P="$(wave_plan_at "$RSS" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T6 | 5 | test | the check | — | — | 30 | REQ-x | $SS_D/T6.md | pending |" \
  "| T7 | 5 | doc | the notes | — | T6 | 30 | REQ-x | $SS_D/T7.md | pending |" \
  "| T8 | 4 | build | the gone | — | — | 30 | REQ-x | c.sh | pending |" \
  "| T9 | 6 | review | the review · questions: adversarial | — | — | 30 | REQ-x | $SS_D/T9.md | pending |" \
  "| T10 | 4 | build | the code still moving | — | — | 30 | REQ-x | d.sh | pending |")"
SS_LOG="$(plan_fixture_log "$SS_P")"; mkdir -p "$RSS/$SS_D"; echo checked > "$RSS/$SS_D/T6.md"; echo read > "$RSS/$SS_D/T9.md"
printf 'run/v1|ev=dispatch|row=%s|name=w-%s|session=%s|at=2026-10-04T01:00:00Z\n' T6 chk "$AV_OLD" T9 crit "$AV_OLD" >> "$SS_LOG"
printf 'run/v1|ev=drop|row=T8|why=drop T8|at=2026-10-04T01:01:00Z\n' >> "$SS_LOG"
seal_fixture "$SS_P" "$SS_LOG"
SS_ST="$(bash -c '. "$1/units.sh" && for r in T6 T7 T8 T9 T10; do printf "%s=%s;" "$r" "$(units_state "$2" "$r")"; done' _ "$SP_SCR/lib" "$SS_P" 2>&1)"
expect_regex "SS-1 the one state: the check task with its record waits on proven, the notes pending, the dropped one done, the read review waits on its cover, the build pending" \
  '^T6=waiting proven;T7=pending;T8=done;T9=waiting cover( adversarial)?;T10=pending;$' "$SS_ST"
SS_LOCK="$(bash -c '. "$1/follow.sh" && _follow_lock "$(line_record "$2")"' _ "$SP_SCR/lib" "$SS_P")"
bash -c '. "$1/line.sh" && _line_me && _line_take "$2" follow && exec sleep 900' _ "$SP_SCR/lib" "$SS_LOCK" >/dev/null 2>&1 &
SS_HOLD=$!
expect_true "SS-2-pre the follower's lock is held" bash -c 'for i in $(seq 50); do [ -s "$1/holder" ] && exit 0; sleep 0.2; done; exit 1' _ "$SS_LOCK"
forget_digest "$RSS"; poke "$RSS" tick
expect_nonempty "SS-2-run the tick printed its decision line (the extractor reads real output)" "$(outg '^poker-tick/v1|')"
expect_eq "SS-2 the follower runs: T6 is said waiting on proven, and neither not landed nor gone" "1|0" \
  "$(outg -c '^poker: WAITING T6 on proven — on no roster')|$(outg -c -e 'NOT-LANDED T6' -e 'GONE T6')"
expect_eq "SS-2c AC-15.3 the review open while the code still moves is said waiting on its cover, never not landed" "1|0" \
  "$(outg -c '^poker: WAITING T9 on cover')|$(outg -c -e 'NOT-LANDED T9' -e 'GONE T9')"
[ "$(outg -c '^poker: WAITING T6 on proven')" = 1 ] || show_out 30
forget_digest "$RSS"; poke "$RSS" tick --watch
expect_eq "SS-2b …and the pass wakes on nothing naming it" "0" "$(outg -c '^bionic watch: .*T6')"
poke "$RSS" sitrep "$SS_P"
expect_contains "SS-3 AC-15.1 the situation report reads the finished check task waiting on proven" "id=T6 step=5 state=running desc=the check note=waiting on proven" "$OUT"
kill "$SS_HOLD" 2>/dev/null; wait "$SS_HOLD" 2>/dev/null
forget_digest "$RSS"; BIONIC_WATCH_KEYS=1 poke "$RSS" tick --watch
expect_eq "SS-4 AC-15.2 the follower gone and none can start: one alert names T6, proven and the act, keyed on the event" \
  "1|1" "$(outg -c '^bionic watch: NOT-LANDED T6 - see where the follower stands (session-poker.sh regression-run); at a red, the fix owed')|$(outg -c 'NOT-LANDED:T6@proven')"
expect_eq "SS-4b …and T6 is not called gone" "0" "$(outg -c 'GONE T6')"
[ "$(outg -c 'NOT-LANDED:T6@proven')" = 1 ] || show_out 6
unbound

section "§CYCLE: a dependency cycle among open rows is a close that could not be forecast, the same on the sheet, the tick and the decision wait line, and the sheet's gather refuses a sheet that says no task is open while tasks are left (REQ-27 AC-27.1, AC-27.2, AC-27.3)"
# T1 and T2 pending, each waiting on the other.
# fails-when: the chain reader drops the scheduler's cycle answer, so the sheet, the tick or the wait line reads an
# empty chain as no task open and forecasts a close (CY-1 to CY-4); the gather prints a sheet whose chain says no task
# is open while its work.left counts tasks (CY-5, CY-5b).
CY="$(made_repo cycle)"; git -C "$CY" branch -M main
CY_P="$(vc_plan "$CY" \
  "| T1 | 4 | build | the first of the pair | implementor | T2, approval:D4 | 30 | REQ-1 | lib/a.sh | pending | — | — |" \
  "| T2 | 4 | build | the second of the pair | implementor | T1 | 30 | REQ-1 | lib/b.sh | pending | — | — |")"
vc_15 "$CY" "$CY_P"; new_roster "$CY"
mkdir -p "$CY/.bionic/docs/record/wave-01-fixture"; printf '# design ledger\n' > "$CY/.bionic/docs/record/wave-01-fixture/design-ledger.md"
cy_m() { printf '%s\n' "$1" | sed -n "s/^$2: \(.*\) — .*/\1/p" | head -1; }
poke "$CY" sitrep; CY_SHEET="$OUT"
expect_eq "CY-0 precondition: the sitrep prints the sheet with both rows left" "0|2 tasks, 60 min" "$RC|$(cy_m "$CY_SHEET" work.left)"
expect_eq "CY-1 (AC-27.1) the sheet's chain names the cycle and predicts no close" \
  "unknown: a cycle among T1,T2|-" "$(cy_m "$CY_SHEET" close.chain)|$(cy_m "$CY_SHEET" close.predicted)"
expect_contains "CY-1b …its basis says the chain is unknown, naming the rows" "basis: the chain is unknown: a cycle among T1,T2" \
  "$(printf '%s\n' "$CY_SHEET" | /usr/bin/grep '^close\.predicted: ')"
forget_digest "$CY"; poke "$CY" tick; CY_TICK="$OUT"
expect_eq "CY-3 (AC-27.1) the tick says the chain is unknown, naming the cycle, and its status line forecasts no close time" \
  "1|1" "$(printf '%s\n' "$CY_TICK" | /usr/bin/grep -c 'CHAIN unknown — a cycle among T1,T2')|$(printf '%s\n' "$CY_TICK" | /usr/bin/grep -c '^poker: sitrep .* · close unknown: a cycle among T1,T2$')"
poke "$CY" decisions put D4 'the pair' T1 "${PUT_PARTS[@]}"; CY_WAIT="$(outg '^wait: ')"
expect_eq "CY-4 (AC-27.1) the decision wait line says the close is unknown, naming the cycle, and never that it holds or moves" \
  "1|0" "$(printf '%s\n' "$CY_WAIT" | /usr/bin/grep -c '^wait: The predicted close is unknown: a cycle among T1,T2\.')|$(printf '%s\n' "$CY_WAIT" | /usr/bin/grep -c 'close holds\|close moves')"
expect_eq "CY-4b (AC-27.2) none of the three says no task is open (CY-1 to CY-4 read each non-empty)" "0" \
  "$(printf '%s\n' "$CY_SHEET" "$CY_TICK" "$CY_WAIT" | /usr/bin/grep -c 'no task is open')"
# A copy of the hooks whose gather reads every chain as empty and no longer calls it unknown while tasks are left, so
# the sheet it would print says no task is open beside work.left 2: the gather's own check is all that stands between.
CY_MUT="$TMPROOT/cy-mutant"; mkdir -p "$CY_MUT"; cp -R "$BIONIC_HOOKS_DIR/" "$CY_MUT/hooks"; ln -s "$BIONIC_SCRIPTS_DIR/payload" "$CY_MUT/payload"
sed -i.orig -e 's/^\(  \)chain="$(sitrep_chain "$plan" "$rows" "$wts" "$edges")" || chain=""$/\1chain=none/' \
  -e 's/; \[ "${fn:-0}" -eq 0 \] || SG_K_CHAIN="unknown: none of the $fn tasks left is pending or active"//' "$CY_MUT/hooks/poker/sitrep.sh"
expect_eq "CY-5a the mutant is planted in both places and parses" "1|0|0" \
  "$(/usr/bin/grep -cx '  chain=none' "$CY_MUT/hooks/poker/sitrep.sh")|$(/usr/bin/grep -c 'tasks left is pending or active' "$CY_MUT/hooks/poker/sitrep.sh")|$(bash -n "$CY_MUT/hooks/poker/sitrep.sh" >/dev/null 2>&1; echo $?)"
CY_POKER="$POKER"; POKER="$CY_MUT/hooks/session-poker.sh"; poke "$CY" sitrep; POKER="$CY_POKER"
expect_eq "CY-5 (AC-27.3) the gather refuses the sheet whose chain says no task is open while work.left is 2: exit 2, naming both, no sheet printed" \
  "2|1|0" "$RC|$(outg -c 'close\.chain says no task is open while work\.left is 2')|$(outg -c '^sheet/v1')"
# The gather's check alone, as hooks/poker/sitrep.sh defines it.
cy_false() { bash -c 'eval "$(sed -n "/^sitrep_false_none()/,/^}/p" "$1")"; shift; sitrep_false_none "$@"' _ "$BIONIC_HOOKS_DIR/poker/sitrep.sh" "$@"; }
expect_eq "CY-5b the check names a false chain or basis while tasks are left, and passes the same words with none left or a chain that names rows" \
  "close.chain says no task is open while work.left is 2|close.predicted's basis says no task is open while work.left is 1|||" \
  "$(cy_false 2 'none: no task is open' 'no task is open; nothing is left to forecast')|$(cy_false 1 'T1, 30 min' 'no task is open; nothing is left to forecast')|$(cy_false 0 'none: no task is open' 'no task is open; nothing is left to forecast')|$(cy_false 2 'T1, 30 min' 'clock.now plus the chain')|"

section "§PACE: the pace takes off the minutes the run waited on the person, each once and none from before the approval, and the wait keeps its own figure (REQ-22 AC-22.1, AC-22.2)"
# FIXTURE FIDELITY: a plan whose two open rows size 120 minutes, approved at the log's own approval instant, a sheet
# printed on a pinned clock 120 minutes later, and step-card asks opened and closed through owed.sh's own owed_open and
# owed_close, offsets in minutes from the approval.
# fails-when: pace.time-used is the wall-clock share again, so a run that waited 60 of its 120 minutes reads 100%
# (PC-1); the spans are summed without joining overlaps (PC-2); a span is not clipped at the approval, so an ask
# opened before it takes off time that was never the run's (PC-3); the wait's own line is dropped (PC-1b).
pc_world() {  # <label> <offset>:<offset>:<key>... -> PC_SHEET: the sheet over a run 120 minutes past its approval
  local r p l ta spec a b k
  r="$(made_repo "pace-$1")"; shift; new_roster "$r"
  p="$(wave_plan_at "$r" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
    "| T1 | 4 | build | the first | implementor | — | 60 | REQ-x | a.sh | pending |" \
    "| T2 | 4 | build | the second | implementor | — | 60 | REQ-x | b.sh | pending |")"
  l="$(plan_fixture_log "$p")"
  ta="$(bash -c '. "$1/time.sh" && iso_epoch "$2"' _ "$SP_SCR/lib" "$(sed -n 's/.*|ev=approval|key=step3|.*|at=\([^|]*\)$/\1/p' "$l")")"
  for spec in "$@"; do
    a="${spec%%:*}"; b="${spec#*:}"; k="${b#*:}"; b="${b%%:*}"
    OWED_ROOT="$r" OWED_PLAN="$p" OWED_SID="$SID" BIONIC_NOW_EPOCH=$((ta + a * 60)) \
      bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_open --answers approved "$2" t q' _ "$SP_SCR/lib" "$k"
    OWED_ROOT="$r" OWED_PLAN="$p" OWED_SID="$SID" BIONIC_NOW_EPOCH=$((ta + b * 60)) \
      bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_close "$2" card' _ "$SP_SCR/lib" "$k"
  done
  seal_fixture "$p" "$l"
  BIONIC_NOW_EPOCH=$((ta + 7200)) poke "$r" sitrep "$p"; PC_SHEET="$OUT"
}
pc_m() { printf '%s\n' "$PC_SHEET" | sed -n "s/^$1: \(.*\) — .*/\1/p" | head -1; }
bound 180
pc_world one 10:70:approve:step1
expect_eq "PC-0 precondition: the sheet prints, its forecast read as 2h, the run 100% of it by the wall clock" "0|100%" "$RC|$(pc_m clock.elapsed-share)"
expect_eq "PC-1 AC-22.1 a run 120 minutes past its approval that waited 60 reads its pace over 60 of 120 minutes" "50%" "$(pc_m pace.time-used)"
expect_regex "PC-1b AC-22.2 …and the wait keeps its own figure, naming the ask" '^60 min: approve:step1$' "$(pc_m waste.waiting-on-you)"
pc_world two 10:50:approve:step1 30:70:approve:step2
expect_eq "PC-2 two overlapping waits count once: 60 minutes joined, not 80 summed" "50%|60 min: approve:step1 and approve:step2" "$(pc_m pace.time-used)|$(pc_m waste.waiting-on-you)"
pc_world clip -60:-30:approve:step1 -30:30:approve:step2
expect_eq "PC-3 a wait before the approval counts nothing and one across it counts from it: 30 minutes, not 90" "75%|30 min: approve:step2" "$(pc_m pace.time-used)|$(pc_m waste.waiting-on-you)"
unbound

section "§CLOSE-LINE: the pass's status line prints the close it worked out whenever the chain was read, and says the chain could not be read only when sitrep_chain says unread, a cycle keeping its own words"
# fails-when: sitrep_gather leaves the unread default over a chain that read, so the tick's status line says the chain could not be read beside a CHAIN line that names it (CLL-1); or the fix reads an unread chain as read (CLL-2).
CLL="$(made_repo closeline)"; git -C "$CLL" branch -M main
CLL_P="$(vc_plan "$CLL" \
  "| T1 | 4 | build | the head of a chain | implementor | — | 30 | REQ-1 | lib/a.sh | pending | — | — |" \
  "| T2 | 4 | build | the tail of a chain | implementor | T1 | 30 | REQ-1 | lib/b.sh | pending | — | — |")"
vc_15 "$CLL" "$CLL_P"; new_roster "$CLL"
mkdir -p "$CLL/.bionic/docs/record/wave-01-fixture"; printf '# design ledger\n' > "$CLL/.bionic/docs/record/wave-01-fixture/design-ledger.md"
forget_digest "$CLL"; poke "$CLL" tick; CLL_TICK="$OUT"
expect_eq "CLL-0 precondition: the tick names the chain it read, T1 then T2, 60 min" "1" \
  "$(printf '%s\n' "$CLL_TICK" | /usr/bin/grep -c 'CHAIN T1→T2 (60 min)')"
expect_eq "CLL-1 the status line over a chain that read prints a close time, and not that the chain could not be read" "1|0" \
  "$(printf '%s\n' "$CLL_TICK" | /usr/bin/grep -c '^poker: sitrep .* · close [0-9][0-9]*:[0-9][0-9]')|$(printf '%s\n' "$CLL_TICK" | /usr/bin/grep -c 'the chain could not be read')"
# Two rows of one id make units_chain refuse its nodes, which is the one way a plan that binds leaves the chain unread.
CLU="$(made_repo closeline-unread)"; git -C "$CLU" branch -M main
CLU_P="$(vc_plan "$CLU" \
  "| T1 | 4 | build | the head of a chain | implementor | — | 30 | REQ-1 | lib/a.sh | pending | — | — |" \
  "| T1 | 4 | build | the same id again | implementor | — | 30 | REQ-1 | lib/b.sh | pending | — | — |")"
vc_15 "$CLU" "$CLU_P"; new_roster "$CLU"
mkdir -p "$CLU/.bionic/docs/record/wave-01-fixture"; printf '# design ledger\n' > "$CLU/.bionic/docs/record/wave-01-fixture/design-ledger.md"
forget_digest "$CLU"; poke "$CLU" tick; CLU_TICK="$OUT"
expect_eq "CLL-2 the status line over a chain sitrep_chain could not read says so, with no close time" "1|0" \
  "$(printf '%s\n' "$CLU_TICK" | /usr/bin/grep -c '^poker: sitrep .* · close unknown: the chain could not be read$')|$(printf '%s\n' "$CLU_TICK" | /usr/bin/grep -c '^poker: sitrep .* · close [0-9][0-9]*:[0-9][0-9]')"

section "§CHAIN-LINEAR: sitrep_chain reads rows past 64,000 bytes in under two seconds, and hands the scheduler their line count, 1 for none"
# fails-when: the line count is a pattern substitution over the rows, which bash runs in time that grows with the square of
# the bytes, so the call over 130 KB of rows takes seconds (CL-2); or the count drifts from the rows' lines, so units_chain
# is handed a ceiling other than the line count, or other than 1 for no rows (CL-3 to CL-3c).
CL_SH="$TMPROOT/cl-chain.sh"
# The newest bash on PATH is the shell the hooks run under; the pattern substitution is slow beyond use under macOS's 3.2.
. "$(dirname "$0")/lib/newest-bash.sh"; CL_BASH="$(ht_newest_bash)"
cat > "$CL_SH" <<'CL'
# <hooks dir> <lib dir> chain -> the rows' bytes, sitrep_chain's exit and answer over 1200 rows, and the seconds it took
# <hooks dir> <lib dir> ceiling <file> <rows> -> the ceiling sitrep_chain hands units_chain, written to <file>
export LC_ALL=en_US.UTF-8
. "$2/loader.sh" 2>/dev/null; export BIONIC_LIB="$2"
bionic_need units.sh units_chain || exit 9
eval "$(awk '/^sitrep_chain[(][)] [{]/ { p = 1 } p; p && /^}/ { exit }' "$1/poker/sitrep.sh")"
now() { perl -MTime::HiRes=time -e 'printf "%.3f\n", time'; }
case "$3" in
chain)
  rows="$(awk -v tb=$'\t' 'BEGIN { for (i = 1; i <= 1200; i++) printf "R%d%stitle of row %d, long enough to read like a plan row%sbuild%sx%simplementor%s-%s10%sREQ-1%slib/a.sh%spending%s-%s-\n", i, tb, i, tb, tb, tb, tb, tb, tb, tb, tb, tb, tb }')"
  edges="$(printf 'R1\tR2\nR2\tR3\nR3\tR4')"
  t0="$(now)"; out="$(sitrep_chain p "$rows" "" "$edges")"; rc=$?; t1="$(now)"
  printf '%s|%s|%s|%s\n' "${#rows}" "$rc" "$out" "$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.2f", b - a }')" ;;
ceiling)
  CF="$4"; units_chain() { cat > /dev/null; printf '%s' "$1" > "$CF"; printf 'chain\t\t0\n'; }
  sitrep_chain p "$5" "" "" > /dev/null ;;
esac
CL
CL_OUT="$("$CL_BASH" "$CL_SH" "$BIONIC_HOOKS_DIR" "$SP_SCR/lib" chain)"
CL_BYTES="${CL_OUT%%|*}"; CL_REST="${CL_OUT#*|}"; CL_SECS="${CL_OUT##*|}"
expect_true "CL-1 precondition: the rows are past 64,000 bytes (${CL_BYTES:-none: $CL_OUT})" test "${CL_BYTES:-0}" -ge 64000
expect_eq "CL-1b …and sitrep_chain over them exits 0 with the chain R1 to R4, 40 min, the sizes the rows carry" \
  "0|chain	R1,R2,R3,R4	40" "${CL_REST%|*}"
expect_true "CL-2 the call over the rows answers in under two seconds (took ${CL_SECS:-none}s)" \
  awk -v s="${CL_SECS:-99}" 'BEGIN { exit !(s < 2) }'
cl_ceiling() { rm -f "$TMPROOT/cl-ceiling"; "$CL_BASH" "$CL_SH" "$BIONIC_HOOKS_DIR" "$SP_SCR/lib" ceiling "$TMPROOT/cl-ceiling" "$1"; cat "$TMPROOT/cl-ceiling" 2>/dev/null; }
expect_eq "CL-3 no rows are a ceiling of 1" "1" "$(cl_ceiling '')"
expect_eq "CL-3b one row is a ceiling of 1" "1" "$(cl_ceiling 'R1	a')"
expect_eq "CL-3c three rows are a ceiling of 3, each line counted whatever it holds" "3" "$(cl_ceiling $'R1\ta\n\nR3\tb c')"

section "§PAGES-STOP: the decision page, the review step's page and the severity page tell the orchestrator no stop at the cap or at a count of fixes, and no code counts fixes against a cap"
# fails-when: a page says a count of fixes stops the run, or names the cap (PG-1b..PG-1d); a line of the code names the
# cap on fixes or counts fixes against one, so a fix can be refused, or a raise written, for a count (PG-3). What a
# raise carries is the decision page's alone, held by scale-profile.test.sh §WHOSE-CALL.
PG_ROOT="${BIONIC_HOOKS_DIR}/.."
for pg in skills/decision/SKILL.md skills/canonical-sdlc/steps/6.md payload/context/severity.md; do
  PG_TEXT="$(cat "$PG_ROOT/$pg")"
  expect_contains "PG-1 $pg reads, and names the section that says whose call a fix is" "Whose call it is" "$PG_TEXT"
  expect_absent "PG-1b $pg does not say a count of fixes stops the run" "stop the run" "$PG_TEXT"
  expect_absent "PG-1c $pg does not say three fixes on one component stop anything" "Three fixes on one component" "$PG_TEXT"
  expect_absent "PG-1d $pg names no cap on fixes" "fix-cap" "$PG_TEXT"
done
# The one line of the code that may name the cap is the raise reader's default: a raise an older run's log holds with a
# row and no allowance reads as the cap's, so that log folds.
pg_cap_lines() {  # <root> -> each line under its hooks and payload/scripts naming the cap on fixes or a count against it
  ( cd "$1" && /usr/bin/grep -rnE 'fix-cap|fix_cap|units_born_counted|LINE_CAP_COUNTS| of cap ' hooks payload/scripts 2>/dev/null || true )
}
PG_CODE="$(pg_cap_lines "$PG_ROOT")"
expect_eq "PG-3a precondition: the search reads the code: it finds the raise reader's default" "1" \
  "$(printf '%s\n' "$PG_CODE" | /usr/bin/grep -c 'function raise_of(')"
expect_eq "PG-3 AC-16.3 AC-17.1 no other line of the code names the cap on fixes or counts fixes against it" "" \
  "$(printf '%s\n' "$PG_CODE" | /usr/bin/grep -v 'function raise_of(' || true)"
PG_PLANT="$TMPROOT/pg-plant"; mkdir -p "$PG_PLANT/hooks/poker" "$PG_PLANT/payload/scripts/lib"
cp "$PG_ROOT/payload/scripts/lib/plan-read.sh" "$PG_PLANT/payload/scripts/lib/plan-read.sh"
{ cat "$PG_ROOT/hooks/poker/plan.sh"; printf '%s\n' '    die "task-add refused — 2 of cap 2 are counted; the person raises the cap: set fix-cap=3 at the card."'; } > "$PG_PLANT/hooks/poker/plan.sh"
PG_PLANTED="$(pg_cap_lines "$PG_PLANT")"
expect_eq "PG-3b with a cap refusal planted in a copy of task-add, the same search finds the raise reader's default and names the plant" "1|1" \
  "$(printf '%s\n' "$PG_PLANTED" | /usr/bin/grep -c 'function raise_of(')|$(printf '%s\n' "$PG_PLANTED" | /usr/bin/grep -v 'function raise_of(' | /usr/bin/grep -c 'set fix-cap=3')"
bash "$PG_ROOT/agents-src/render.sh" --check > "$TMPROOT/pg-render.out" 2>&1
expect_eq "PG-2 the committed pages match a fresh render (exit 0)" "0" "$?"

section "§PAGES-FRAME: the decision page shows one frame, the one the put prints, and holds each rule of asking"
# fails-when: a second form's heading is put back (PF-1); the page's frame and the printer's differ (PF-2); one of its rules is cut (PF-3).
PF_PG="$PG_ROOT/skills/decision/SKILL.md"
expect_eq "PF-1 AC-15.1 the page's headings are the rule, the frame, when it applies and the put, and no other form" \
  "Whose call it is,The frame,When it applies,The put" "$(sed -n 's/^##* //p' "$PF_PG" | sed 1d | paste -sd, -)"
# The page's example, put by its own parts, must print as the page shows it.
PF_SHOWN="$(awk '/^```/ { f = 0 } f || /^━━━ DECISION/ { f = 1; print }' "$PF_PG")"
PF_ARGS=(); PF_T=""
while IFS= read -r l; do
  case "$l" in
    ''|'━━━'*|'Would change'*|'Reply '*) ;;
    'Principle: '*) PF_ARGS+=(--principle "${l#*: }") ;;
    '- '*) PF_ARGS+=(--fact "${l#- }") ;;
    [1-9]'. '*' (a patch)') l="${l#*. }"; PF_ARGS+=(--patch "${l% (a patch)}") ;;
    [1-9]'. '*) PF_ARGS+=(--option "${l#*. }") ;;
    'To undo: '*) PF_ARGS+=(--undo "${l#*: }") ;;
    'Recommended: option '*) l="${l#Recommended: option }"; PF_ARGS+=(--recommends "${l%%.*}" --why "${l#*Why: }") ;;
    *) PF_T="$l" ;;
  esac
done <<< "$PF_SHOWN"
poke "$CY" decisions put D7 "$PF_T" --holds none ${PF_ARGS[@]+"${PF_ARGS[@]}"}
expect_eq "PF-2 AC-15.1 the frame the page shows is the frame the put prints for its parts, line for line" "0|$PF_SHOWN" "$RC|$(printf '%s\n' "$OUT" | sed -n '/DECISION/,$p')"
PF=""
while IFS='~' read -r a b c; do PF="$PF$(/usr/bin/grep -F "$a" "$PF_PG" | /usr/bin/grep -F "$b" | /usr/bin/grep -cF "$c") "; done <<'PF_RULES'
does not fit~two decisions~split it
One question per message~every open decision~only when the person asks
A review the decision holds waits for it~no repeat review~while the decision is open
/bionic:decision --open`~session-poker.sh decisions open`~every open decision
/bionic:decision --all`~session-poker.sh decisions`~every decision of the run
Show either print whole~in one fenced block~put no decision
PF_RULES
expect_eq "PF-3 AC-15.3 AC-16.4 AC-13.3 AC-16.5 the page says each once: the split, one question a message and the list on request, the held review, --open, --all, and either shown whole with no decision put" "1 1 1 1 1 1 " "$PF"

section "§PAGES-FACTS: at an approval the step pages have every fact shown, then what could change the person's mind, then the question, and no page lets a summary or a card stand in for them"
# fails-when: a page loses the shared block or its put or approve command; the block's parts change order; a page tells the
# person anything beside the block, as a bracketed summary does; a page or template orders a card.
PP_ROOT="${BIONIC_HOOKS_DIR}/.."
PP_TMPL="agents-src/templates/skills/canonical-sdlc"
PP_PAGES="0:step0 1:step1 2:step2 3:plan"
pp_part() {  # <page> <put name> -> the page from the paragraph of its put command to the one of its approve command
  awk -v a="session-poker.sh put $2" -v b="session-poker.sh approve $2" 'index($0, a) { f = 1 } f { print } f && index($0, b) { exit }' "$1" 2>/dev/null
}
pp_block() { pp_part "$1" "$2" | sed -n '/^<!-- APPROVAL-FACTS-BEGIN -->$/,/^<!-- APPROVAL-FACTS-END -->$/p' | sed '1d;$d'; }
pp_order() {  # <text> <words>... -> yes when each stands in the text after the one before it
  local t="$1" w; shift
  for w in "$@"; do case "$t" in *"$w"*) t="${t#*"$w"}" ;; *) printf 'no: %s' "$w"; return ;; esac; done; printf yes
}
# What the person is told is the block's to say: beside it, a page names no telling and no measure of brevity.
pp_beside() {  # <page> <put name> -> each phrase outside the block that tells the person something
  pp_part "$1" "$2" | sed '/^<!-- APPROVAL-FACTS-BEGIN -->$/,/^<!-- APPROVAL-FACTS-END -->$/d' \
    | /usr/bin/grep -oiE '(tell|show|give|say to|remind) (the (person|user|human)|them)|being approved|one line each|full text is|summar[a-z]*|in short|briefly' || true
}
for pp in $PP_PAGES; do
  pg="$PP_ROOT/skills/canonical-sdlc/steps/${pp%%:*}.md"; PP_B="$(pp_block "$pg" "${pp#*:}")"
  expect_eq "PP-1 AC-18.1 steps/${pp%%:*}.md: every fact in groups with its value, none left out, then what could change their mind, then the question" "yes" \
    "$(pp_order "$PP_B" 'every fact the command prints' 'headed groups' 'each with its value' 'leave none out' 'what could change their mind' 'the question')"
  expect_eq "PP-4 AC-18.3 …nothing beside the block tells the person a shorter account" "" "$(pp_beside "$pg" "${pp#*:}")"
done
sed 's/^What could change their mind:/Tell the person what is being approved (the requirements, one line each). &/' "$PP_ROOT/skills/canonical-sdlc/steps/1.md" > "$TMPROOT/pp-short.md"
expect_eq "PP-4b precondition: the same search names a bracketed summary planted in a copy of a page" "Tell the person,being approved,one line each" \
  "$(pp_beside "$TMPROOT/pp-short.md" step1 | paste -sd, -)"
pp_card_orders() {  # <file>... -> each line that runs a drawn card, or orders a card shown whole or unaltered
  /usr/bin/grep -nE 'card\.sh"? (opening|step[0-3]|sitrep)' "$@" 2>/dev/null
  /usr/bin/grep -niE 'card' "$@" 2>/dev/null | /usr/bin/grep -iE 'unaltered|exactly as printed|renders it whole'
  return 0
}
PP_ALL="$(cd "$PP_ROOT" && find skills agents-src/templates agents-src/blocks payload/context -name '*.md*' -type f 2>/dev/null | LC_ALL=C sort)"
cp "$PP_ROOT/$PP_TMPL/SKILL.md.tmpl" "$TMPROOT/pp-planted.tmpl"
printf '%s\n' 'Show the card exactly as printed, inside one fenced code block.' >> "$TMPROOT/pp-planted.tmpl"
expect_eq "PP-2a precondition: the search finds one more line in a copy of the skill's template with an order to show a card unaltered planted in it" "1" \
  "$(( $(pp_card_orders "$TMPROOT/pp-planted.tmpl" | /usr/bin/grep -c .) - $(pp_card_orders "$PP_ROOT/$PP_TMPL/SKILL.md.tmpl" | /usr/bin/grep -c .) ))"
expect_ne "PP-2b precondition: the search reads the pages and templates, the step pages among them" "0" \
  "$(printf '%s\n' "$PP_ALL" | /usr/bin/grep -c 'steps/0.md')"
# shellcheck disable=SC2086  # the list splits into its paths, none holding a blank
expect_eq "PP-2 no page or template runs a drawn card or orders one shown whole or unaltered" "" \
  "$(cd "$PP_ROOT" && pp_card_orders $PP_ALL)"

section "§DOCUMENT-SENT: the approval of the requirements, the design and the plan ends by sending the document itself, which each step's facts name last"
# fails-when: a page gives a path where the file could be sent, or names one tool as the only way; the facts name the document
# before another fact, or a path that is no file.
for pp in 1:step1 2:step2 3:plan; do
  PP_B="$(pp_block "$PP_ROOT/skills/canonical-sdlc/steps/${pp%%:*}.md" "${pp#*:}")"
  expect_eq "DS-1 AC-18.9 steps/${pp%%:*}.md: the approval ends by sending the file, its full path only where the session has no tool for it, no tool named" "yes|0" \
    "$(pp_order "$PP_B" 'the question' 'ends by sending the document the facts name last' 'the file itself' "the session's tool for handing over a file" 'full path only where there is none')|$(/usr/bin/grep -c 'SendUserFile' <<< "$PP_B")"
done
bound 180
RDS="$(made_repo document-sent)"; git -C "$RDS" checkout -q -b wave/01-fixture; mkdir -p "$RDS/tests"
printf '#!/bin/bash\nsection "§ONE: the one section"\n' > "$RDS/tests/a.test.sh"; ( cd "$RDS" && git add tests && git commit -qm tests ) >/dev/null 2>&1
PDS="$(plan_fixture --current 1 "$RDS/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | The first build. It lands. | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |")"
LDS="$(plan_fixture_log "$PDS")"; /usr/bin/grep -v 'ev=approval' "$LDS" > "$LDS.t" && mv "$LDS.t" "$LDS"; seal_fixture "$PDS" "$LDS"; bound_marker "$RDS" "$SID" "$PDS"
DS_S="${PDS%/plans/*}/specs/epic-99-fixture/wave-01-fixture"; plan_fixture_requirements "$DS_S.requirements.md"; plan_fixture_spec "$DS_S.spec.md"
for pp in "0:step0:$PDS" "1:step1:$DS_S.requirements.md" "2:step2:$DS_S.spec.md" "3:plan:$PDS"; do
  n="${pp%%:*}"; pp="${pp#*:}"; doc="${pp#*:}"
  bash -c '. "$1/proof.sh" && proof_step_event "$2" "$3"' _ "$SP_SCR/lib" "$PDS" "$n"
  poke "$RDS" put "${pp%%:*}"; DS_RC="$RC"
  # The facts are the lines before the question; the document is the last of them, once, and it is a file.
  DS_F="$(printf '%s\n' "$OUT" | sed '/^question: /,$d')"; DS_L="$(printf '%s\n' "$DS_F" | sed -n '$s/^document: //p')"
  expect_eq "DS-2 AC-18.9 put ${pp%%:*}: more than one fact, the last of them the document, once, a file named in full, the question after it" "0|yes|1|/|${doc##*/}|file|1" \
    "$DS_RC|$([ "$(printf '%s\n' "$DS_F" | /usr/bin/grep -c .)" -gt 3 ] && echo yes)|$(printf '%s\n' "$DS_F" | /usr/bin/grep -c '^document: ')|${DS_L:0:1}|${DS_L##*/}|$([ -f "$DS_L" ] && echo file)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^question: ')"
  poke "$RDS" approve "${pp%%:*}"
done
unbound

section "§NO-REPEAT: no page or print has the person told again what they were told, and an open question is named again by its key alone"
# fails-when: the skill page orders the version line the start shows; a page orders the release's print shown, which the print
# orders itself; the tick orders a request it sends put to the person; a question open before is printed whole; the list the
# person answers from names one by its key.
for pg in skills/canonical-sdlc/SKILL.md "$PP_TMPL/SKILL.md.tmpl"; do
  NR_OPEN="$(awk '/^## Load-time announcement/ { f = 1; next } f && NF { print; exit }' "$PP_ROOT/$pg" 2>/dev/null)"
  expect_eq "NR-1 AC-20.2 $pg opens on the triple in one sentence, and does not say the version line again" "yes|0" \
    "$(pp_order "$NR_OPEN" 'First user-facing action' 'the triple in one sentence')|$(/usr/bin/grep -c 'version' <<< "$NR_OPEN")"
done
expect_contains "NR-1b …the session's start shows it" 'version.sh' "$(cat "$BIONIC_HOOKS_DIR/opening-line.sh")"
nr_orders() {  # <root> <file>... -> each file that orders the release's print shown, a line of it naming the print or the approval
  local r="$1"; shift
  ( cd "$r" && /usr/bin/grep -lE '(release-approval|[Rr]elease approval|on the approval).*(whole print|print whole|shown whole|as printed|fenced)' "$@" 2>/dev/null || true ) | paste -sd, -
}
mkdir -p "$TMPROOT/nr/a"; printf '%s\n' '`release-approval` prints the facts: show the whole print in one fenced block.' > "$TMPROOT/nr/a/p.md"
expect_eq "NR-2a precondition: the search names a page the order is planted in" "a/p.md" "$(nr_orders "$TMPROOT/nr" a/p.md)"
# shellcheck disable=SC2086  # the list splits into its paths, none holding a blank
expect_eq "NR-2 AC-20.2 no page orders the release's print shown: the print's own first line does" "" "$(nr_orders "$PP_ROOT" $PP_ALL)"

RNR="$(make_repo no-repeat)"; new_roster "$RNR"; bound_ago "$RNR"
printf 'gate/v1|at=2026-10-11T00:00:00Z|session=%s|asker=lead|category=credentials|head=cat ~/.ssh/id_ed25519\n' "$SID" > "$RNR/.bionic/tmp/gate-$SID.state"
poke "$RNR" tick
expect_eq "NR-3 AC-20.2 the tick names a denied request and that it asks it, and orders no one to put it to them" "1|1|0" \
  "$(outg -c 'GATE lead — credentials: ')|$(outg -c 'this tick asks of the person: do not perform it')|$(outg -ci 'to the human\|notify channel')"

RNQ="$(make_repo asked-before)"; PNQ="$(s34_plan "$RNQ" 4)"
nr_ow() { OWED_ROOT="$RNQ" OWED_PLAN="$PNQ" OWED_SID="$SID" BIONIC_NOW_EPOCH=1767261600 bash -c '. "$1/owed.sh" >/dev/null 2>&1; eval "$2"' _ "$SP_SCR/lib" "$1"; }
nr_ask() { nr_ow "owed_open --answers '$2' $1 t 'Is it so?' >/dev/null; owed_said $1"; }
# One key of each form of ask: answered in words, closed by an event, and a decision's, filed under another key.
NR=""; NR_W=""
while read -r k a w; do
  NR="$NR$(nr_ask "$k" "$a")/$(nr_ask "$k" "$a") "; NR_W="${NR_W}Asked the person ($w): Is it so? $([ "$a" = - ] && echo "Close it: $(nr_ow "owed_closer $w")." || echo "Reply \"$a\".")/Still open ($w): session-poker.sh decisions open shows it whole. "
done <<'NR_ASKS'
approve:size-room big approve:size-room
hold:merge - hold:merge
approve:D7 maybe decide:D7
NR_ASKS
expect_eq "NR-4 AC-20.2 a question is printed whole when it opens, and by its key alone when it is raised again" "$NR_W" "$NR"
expect_eq "NR-4b two opened by one command are each whole" "2" "$(nr_ow 'owed_open --answers a x:1 t q >/dev/null; owed_open --answers b x:2 t q >/dev/null; owed_said x:1; owed_said x:2' | /usr/bin/grep -c '^Asked the person')"
nr_ow 'owed_close hold:merge t' >/dev/null
expect_eq "NR-4c a closed one is not named (exit 1), and asked anew it is whole" "1||Asked the person (hold:merge)" "$(nr_ow 'owed_said hold:merge; echo "$?|"' | tail -1)$(nr_ow 'owed_said hold:merge')|$(nr_ask hold:merge - | cut -d: -f1,2)"
poke "$RNQ" decisions open
expect_eq "NR-5 the list the person answers from shows each other open question whole, though it was asked before" "1|1|1|0" \
  "$(outg -c '^Asked the person (approve:size-room): Is it so? Reply "big"')|$(outg -c '^Asked the person (hold:merge): Is it so? Close it: ')|$(outg -c '^Asked the person (decide:D7): Is it so? Reply "maybe"')|$(outg -c 'Still open (')"

section "§QUEUE-STATUS: the status line, the tick's and --line's alike, names the landing in progress, the landings queued in record order and the last landed, in the words the sheet gives each row"
# fails-when: the status line skips the queue, so a queued row is missing from it (QS-1); it words a row another way
# than the sheet (QS-3); it keeps a landing in the queue after its row is published (QS-4); or the tick's line and --line differ (QS-2).
bound 180
RQS="$(make_repo queue-status)"; new_roster "$RQS"
QS_PLAN="$(wave_plan_at "$RQS" 'epic-99-fixture/wave-02-fixture.plan.md' "-" \
  "| T1 | 4 | build | the first row | implementor | — | 10 | REQ-1 | a.sh | landed |" \
  "| T2 | 4 | build | the second row | implementor | — | 10 | REQ-1 | b.sh | active |" \
  "| T3 | 4 | build | the third row | implementor | — | 10 | REQ-1 | c.sh | active |" \
  "| T4 | 4 | build | the fourth row | implementor | — | 10 | REQ-1 | d.sh | active |")"
QS_C="$(printf 'c%.0s' $(seq 40))"
qs_ev() { bash -c '. "$1/line.sh" && shift && line_event "$@"' _ "$SP_SCR/lib" "$QS_PLAN" "$@"; }
qs_ready() { qs_ev ready "row=$1" "name=wx-$1" "commit=$QS_C" "branch=wt/$1" "tree=/x/$1" suites=a.test.sh,b.test.sh,c.test.sh debt=none; }
qs_ready T1; qs_ev published row=T1 "commit=$QS_C" kind=queue by=orchestrator why=x
qs_ready T2; qs_ready T3; qs_ready T4
qs_ev candidate row=T2 "base=$QS_C" "commit=$QS_C" tree=/x/L suites=a.test.sh,b.test.sh,c.test.sh
qs_line() { forget_digest "$RQS"; poke "$RQS" sitrep "$QS_PLAN" --line; QS_LINE="$OUT"; QS_RC="$RC"; poke "$RQS" sitrep "$QS_PLAN"; QS_SHEET="$OUT"; }
qs_line
expect_eq "QS-0 precondition: --line prints the status and exits 0" "0|1" "$QS_RC|$(printf '%s\n' "$QS_LINE" | /usr/bin/grep -c '^[0-9]* of [0-9]* tasks · owed: ')"
expect_eq "QS-1 --line ends on the landing in progress, the landings queued in order and the last landed" \
  "4/2 in its landing · 4/3, 4/4 queued · last landed 4/1" "$(printf '%s\n' "$QS_LINE" | sed -n 's/^.* · close [^·]* · //p')"
forget_digest "$RQS"; poke "$RQS" tick
qs_nocl() { sed 's/ · close [^·]* · / · close · /'; }  # the close is a clock minute, and the two runs may straddle one
expect_eq "QS-2 the tick's status line is --line's, byte for byte, but for the close's clock minute" "poker: sitrep $(printf '%s\n' "$QS_LINE" | qs_nocl)" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: sitrep ' | qs_nocl)"
expect_eq "QS-3 the sheet words the same three rows: the first in its landing, the others queued behind the one before" \
  "T2 in its landing|T3 queued behind 4/2|T4 queued behind 4/3" \
  "$(printf '%s\n' "$QS_SHEET" | sed -n 's/^task: id=\(T[234]\) .* note=\(.*\)$/\1 \2/p' | paste -sd'|' -)"
qs_ev published row=T2 "commit=$QS_C" kind=queue by=orchestrator why=x
qs_line
expect_eq "QS-4 a landing the log has published leaves the queue and is the last landed: the two rows left are queued" \
  "4/3, 4/4 queued · last landed 4/2" "$(printf '%s\n' "$QS_LINE" | sed -n 's/^.* · close [^·]* · //p')"
unbound

section "§DIAGNOSE: a failed confirming read's findings are fixed only after a diagnosis, asked of the second opinion and recorded since that read; each fix born after it carries its id"
# FIXTURE FIDELITY: a plan at Step 4, an adversarial reading failed at the code with one finding, fixed by T31, then a
# second adversarial reading failed at T31's head; a diagnosis planted before that second reading; the real verbs and
# the stub claude above, so no case reaches the live model.
# fails-when: the first failed reading's fix is refused or asked for a diagnosis (DG-1, DG-2); a fix of the confirming
# read's finding is born with no diagnosis, or one older than that read admits it (DG-3); a diagnosis is recorded with no
# opinion asked, or over an objection (DG-4); its record lacks the question, what was missed, the opinion's id or answer
# (DG-5); the fix born after it does not name it (DG-6); a diagnosis missing a fact is taken (DG-7); a typed rating's
# fix is born while one is owed (DG-3c); two readings in one record are read as one (DG-9, DG-10), or one as two (DG-8).
bound 180
. "$(dirname "$0")/lib/fixed-reading.sh"
RDG="$(made_repo diagnose)"; PDG="$(s34_plan "$RDG" 4)"; LDG="$(plan_fixture_log "$PDG")"
DG_C1="$(s57_commit "$RDG" lib/x.sh 'T1: the code')"; DG_C2="$(s57_commit "$RDG" lib/f1.sh 'T31: the first fix')"
DG_R1=record/wave-01-fixture/critic-adversarial.md; DG_R2=record/wave-01-fixture/critic-adversarial-2.md
mkdir -p "$RDG/.bionic/docs/record/wave-01-fixture"
fr_record "$DG_C1" "$DG_C1" adversarial fail piece 1 > "$RDG/.bionic/docs/$DG_R1"
fr_record "$DG_C1" "$DG_C2" adversarial fail piece 1 > "$RDG/.bionic/docs/$DG_R2"
dg_log() { log_untag < "$LDG"; }
dg_plant() { printf '%s\n' "$@" >> "$LDG"; seal_fixture "$PDG" "$LDG"; }
dg_add() { ta_add "$RDG" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" --born "$3"; }
dg_born() { dg_log | /usr/bin/grep "ev=born|row=$1|" || :; }
dg_diag() { poke "$RDG" diagnose adversarial 'the writers share one error path' --cause 'each writer drops its own error' \
  --belongs 'lib/f.sh' --adds 20 "$@"; }
dg_calls() { dg_log | /usr/bin/grep -c '|ev=ruling|.*|by=diagnosis|' || :; }
dg_plant "$(fr_proof "$DG_C1" "$DG_R1" adversarial fail piece 2026-11-02T00:02:00Z)"

op_reply '{\"ok\": true}'
dg_add T31 lib/f1.sh "$DG_R1#1"
expect_eq "DG-1 AC-5.1 a fix of the question's first failed reading is born (exit 0), and no diagnosis is in the log" "0|1|0" \
  "$RC|$(dg_born T31 | /usr/bin/grep -c .)|$(dg_calls)"
expect_absent "DG-1b …its born event names no diagnosis (DG-1 read the line)" "diag=" "$(dg_born T31)"
dg_add T35 lib/f2.sh 'review S2 on'
expect_eq "DG-1c a typed rating's fix, no diagnosis owed, is born (exit 0)" "0|1" "$RC|$(dg_born T35 | /usr/bin/grep -c .)"
dg_diag --missed 'each fix read one writer'
expect_eq "DG-2 a diagnosis with no failed confirming read is refused (exit 1), no opinion asked, nothing recorded" "1|0|0" \
  "$RC|$(op_count)|$(dg_calls)"
expect_contains "DG-2b …saying the first failed reading's findings are fixed directly" "fixed directly" "$OUT"

DG_OLD="$(bash -c '. "$1/time.sh" && iso_epoch 2026-11-02T00:03:00Z' _ "$SP_SCR/lib")"
dg_plant "run/v1|ev=ruling|id=rdg-old|row=|writer=-|question=adversarial|recorded=$DG_OLD|cause=an older cause|belongs=lib|missed=an older miss|adds=5|opinion=o-old|answer=pass|by=diagnosis|text=an older call|at=2026-11-02T00:03:00Z" \
  "$(fr_proof "$DG_C2" "$DG_R2" adversarial fail piece 2026-11-02T00:05:00Z)"
dg_add T32 lib/f1.sh "$DG_R2#1"
expect_eq "DG-3 AC-5.2 a fix of the failed confirming read's finding, a diagnosis recorded only before that read, is refused (exit 1): nothing born, one unborn event" \
  "1|0|1" "$RC|$(dg_born T32 | /usr/bin/grep -c .)|$(dg_log | /usr/bin/grep -c 'ev=unborn|row=T32|' || :)"
expect_contains "DG-3b …naming the diagnose verb and each fact it takes" \
  "diagnose adversarial '<what the next fix changes>' --cause '<the cause behind the failures>' --belongs '<where it belongs>' --missed '<why the last attempt missed it>' --adds <minutes>" "$OUT"
dg_add T36 lib/f3.sh 'review S2 on'
expect_eq "DG-3c …one while it is owed is refused (exit 1): nothing born" "1|0" "$RC|$(dg_born T36 | /usr/bin/grep -c .)"
expect_regex "DG-3d …told to name its finding" "names no finding, while adversarial owes a diagnosis.*task-add T36 --born <record>#<n>" "$OUT"

op_reply '{\"ok\": false, \"reason\": \"merge the writers first\"}'
dg_diag --missed 'each fix read one writer'
expect_eq "DG-4 AC-5.3 the second opinion objects: refused (exit 1), asked once, its objection recorded and no diagnosis" "1|1|1|1" \
  "$RC|$(op_count)|$(dg_log | /usr/bin/grep -c '|ev=opinion|.*|answer=object|reason=merge the writers first|' || :)|$(dg_calls)"
op_reply '{\"ok\": true}'
dg_diag --missed 'each fix read one writer, never their path'   # an objection stands against the words it was made on
DG_ID="$(printf '%s\n' "$OUT" | sed -n 's/^poker: diagnose — \(r[^ ]*\) .*/\1/p')"
DG_L="$(dg_log | /usr/bin/grep "|ev=ruling|id=$DG_ID|" || :)"
DG_O="$(dg_log | /usr/bin/grep '|ev=opinion|.*|answer=pass|' | sed -n 's/^run\/v1|ev=opinion|id=\(o[^|]*\)|.*/\1/p' | tail -1)"
expect_eq "DG-5 AC-5.3 the opinion passing: the diagnosis is recorded (exit 0), the opinion asked once" "0|1|2" "$RC|$(op_count)|$(dg_calls)"
expect_regex "DG-5b …one call of no writer, holding its question, cause, where it belongs, what was missed, its minutes, the opinion's id and answer" \
  "\|row=\|writer=-\|question=adversarial\|recorded=[0-9]+\|cause=each writer drops its own error\|belongs=lib/f.sh\|missed=each fix read one writer, never their path\|adds=20\|opinion=$DG_O\|answer=pass\|by=diagnosis\|text=the writers share one error path\|" "$DG_L"
dg_add T32 lib/f1.sh "$DG_R2#1"
expect_eq "DG-6 AC-5.4 the fix of the confirming read's finding is born now (exit 0)" "0|1" "$RC|$(dg_born T32 | /usr/bin/grep -c .)"
expect_contains "DG-6b …its born event names the newest diagnosis since that read, never the older one" "|diag=$DG_ID|" "$(dg_born T32)"
expect_contains "DG-6c …and task-add says so" "task-add — T32 carries the diagnosis $DG_ID" "$OUT"
dg_add T36 lib/f3.sh 'review S2 on'
expect_eq "DG-6d …and born once it is recorded (exit 0)" "0|1" "$RC|$(dg_born T36 | /usr/bin/grep -c .)"
poke "$RDG" diagnose adversarial 'x' --cause c --belongs b --adds 5
expect_eq "DG-7 a diagnosis with no --missed is the usage error (exit 2), nothing recorded" "2|2" "$RC|$(dg_calls)"
expect_contains "DG-7b …naming it" "--missed" "$OUT"
poke "$RDG" diagnose speed 'x' --cause c --belongs b --missed m --adds 5
expect_eq "DG-7c a diagnosis of no question the run reads is refused (exit 1), nothing recorded" "1|2" "$RC|$(dg_calls)"
# Every structure reading is in one record, each added after the last as a confirming reader writes it.
DG_S=record/wave-01-fixture/critic-structure.md
dg_read() {  # <to> <scope> <minute>
  fr_record "$DG_C1" "$1" structure fail "$2" 1 >> "$RDG/.bionic/docs/$DG_S"
  dg_plant "$(fr_proof "$1" "$DG_S" structure fail "$2" "2026-11-02T00:$3:00Z")"
}
dg_read "$DG_C1" piece 02; dg_read "$DG_C1" whole 03
dg_add T33 lib/f1.sh "$DG_S#1"
expect_eq "DG-8 one failed reading registered twice is a first failure: its fix is born" "0|1" "$RC|$(dg_born T33 | /usr/bin/grep -c .)"
dg_read "$DG_C2" piece 05
dg_add T34 lib/f3.sh "$DG_S#1"
expect_eq "DG-9 a second one in the same record owes a diagnosis: its fix is refused" "1|0|1" \
  "$RC|$(dg_born T34 | /usr/bin/grep -c .)|$(outg -c "at ${DG_C1:0:12} failed, and no diagnosis of structure")"
for dg_i in 1 2 3; do dg_plant "$(fr_diagnosis "rs$dg_i" structure 1 2026-11-02T00:04:00Z)"; done
dg_add T34 lib/f3.sh "$DG_S#1"
expect_eq "DG-10 …and its passes spent, the loop stops and the person is asked" "1|1|1" \
  "$RC|$(outg -c 'passes are spent')|$(dg_log | /usr/bin/grep -c '|ev=ask|key=budget:passes|' || :)"
unbound


section "§LOOP-STOP: past its passes a question takes no diagnosis and no fix, one passes ask opens for the whole review with one fixed answer, a grant of passes runs that many passes asking nothing, and the rest of the run carries on"
# FIXTURE FIDELITY: §59's world at Step 4 and the reviewer w-crit dealt adversarial; each
# adversarial reading registered by proof-add, the structure readings and diagnoses planted; the real verbs, the stub
# claude above and the person's choices given on the command.
# fails-when: the cap is under three, so the second diagnosis is refused (LS-1b); a fourth diagnosis is taken (LS-2); the
# failed reading past the cap opens no passes ask, a second, one without its answer, the diagnosis or the finding, or
# takes the question's own waiver ask (LS-3); a diagnosis or a fix of the question is taken before the reply (LS-4,
# LS-5); a refusal opens a second round (LS-6); the stop holds a fix of another question (LS-7); a further failed
# reading puts the ask again (LS-7b, LS-7c); the raise of passes leaves the ask open (LS-8); a pass inside the grant is
# refused or asks (LS-9); the spent grant asks no more, or wants other words (LS-10); the grant is read for one question
# only (LS-11); a second stopped question opens an ask of its own (LS-12); a waiver closes the ask while another question
# is stopped, or leaves it open once none is (LS-13); a refusal after the waiver does not say the question is waived
# (LS-14); the ask does not open again at the next failure (LS-15); a typed rating's fix is born (LS-5c).
bound 300
. "$(dirname "$0")/lib/fixed-reading.sh"
LS_ADV="$S59_REL/critic-adversarial.md"
s59_world loop-stop "" "| T1 | 4 | build | the code | implementor | — | 30 | REQ-1 | a.sh | — | — | landed |  |" \
  "| T6 | 6 | review | the critic's read | — | — | 30 | REQ-1 | $LS_ADV | — | — | pending | approval:plan, live:head:adversarial |"
RLS="$R59W"; PLS="$P59W"; LLS="$(plan_fixture_log "$PLS")"; LS_WT="$RLS/.worktrees/01-fixture"
printf '%s|questions=adversarial\n' "$(roster_row_fixture session="$SID" name=w-crit agent_id=a-w-crit subagent_type=bionic:critic \
  status=confirmed deliverable="$LS_ADV" files="$LS_ADV")" >> "$(roster_of "$RLS")"
ls_log() { log_untag < "$LLS"; }
ls_rec() { [ "$1" = 1 ] && printf 'record/wave-01-fixture/critic-adversarial.md' || printf 'record/wave-01-fixture/critic-adversarial-%s.md' "$1"; }
ls_read() {  # <n> <from> <to> [<findings> [<rating of the first>]] -> OUT, RC: the n-th adversarial reading, failed, registered
  fr_record "$2" "$3" adversarial fail piece "${4:-1}" | sed "s/^finding: 1 S2 /finding: 1 ${5:-S2} /" > "$RLS/.bionic/docs/$(ls_rec "$1")"
  bash -c '. "$1/log.sh" && RUN_LOG="$2" log_append dispatch row=T6 name=w-crit brief=b sum=s' _ "$SP_SCR/lib" "$LLS"
  poke "$RLS" proof-add review "$(ls_rec "$1")" --question adversarial --reader w-crit
}
ls_next() {  # <n> [<findings> [<rating>]] -> the n-th reading, of a new landing from the newest reading's head, LS_H at it
  local h="$LS_H"
  ( printf '%s\n' "$1" >> "$LS_WT/a.sh" && git -C "$LS_WT" commit -qam "landing $1" ) >/dev/null 2>&1
  LS_H="$(git -C "$LS_WT" rev-parse HEAD)"; ls_read "$1" "$h" "$LS_H" "${2:-1}" "${3:-S2}"
}
ls_add() { ta_add "$RLS" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" --born "$3"; }
LS_K=0   # numbers each diagnosis's words, since the same words are asked about once
ls_diag() { poke "$RLS" diagnose "$@" adversarial 'the writers share one error path' --cause 'each writer drops its own error' \
  --belongs 'lib/f.sh' --missed "each fix read one writer, pass $((LS_K += 1))" --adds 20; }
ls_diags() { ls_log | /usr/bin/grep -c "|ev=ruling|.*|question=${1:-adversarial}|.*|by=diagnosis|" || :; }
ls_born() { ls_log | /usr/bin/grep -c "|ev=born|row=$1|" || :; }
ls_opens() { ls_log | /usr/bin/grep -c "|ev=ask|key=${1:-budget:passes}|.*|answers=passes <n>" || :; }
ls_ans() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_answers_of "$4"' _ "$SP_SCR/lib" "$RLS" "$PLS" "${1:-budget:passes}" | paste -sd';' -; }
ls_prompt() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list' _ "$SP_SCR/lib" "$RLS" "$PLS" | awk -F'\t' '$1 == "budget:passes" { print $4 }'; }
ls_plant() {  # <record> <at> -> a failed structure reading of one finding, planted with its proof
  fr_record "$S59W_B" "$S59W_C" structure fail piece 1 > "$RLS/.bionic/docs/$1"
  printf '%s\n' "$(fr_proof "$S59W_C" "$1" structure fail piece "$2")" >> "$LLS"; seal_fixture "$PLS" "$LLS"
}
LS_BASE="$(git -C "$RLS" rev-parse "$S59W_A^")"
op_reply '{\"ok\": true}'
ls_read 1 "$LS_BASE" "$S59W_A"; LS_RC="$RC"; ls_add T31 lib/f1.sh "$(ls_rec 1)#1"; LS_RC="$LS_RC|$RC"
ls_read 2 "$S59W_A" "$S59W_B"; LS_RC="$LS_RC|$RC"; ls_diag; LS_RC="$LS_RC|$RC"
LS_D1="$(printf '%s\n' "$OUT" | sed -n 's/^poker: diagnose — \(r[^ ]*\) .*/\1/p')"
ls_add T32 lib/f1.sh "$(ls_rec 2)#1"; LS_RC="$LS_RC|$RC"
expect_eq "LS-1 setup: two failed readings registered, the first fixed directly, the diagnosis of the second recorded and its fix born" \
  "0|0|0|0|0|1|1" "$LS_RC|$(ls_diags)|$(ls_born T32)"
[ "$LS_RC" = "0|0|0|0|0" ] || show_out 4
ls_read 3 "$S59W_A" "$S59W_B"; LS_RC="$RC"; ls_diag; LS_RC="$LS_RC|$RC"
ls_read 4 "$S59W_A" "$S59W_B"; LS_RC="$LS_RC|$RC"; ls_diag; LS_RC="$LS_RC|$RC"
expect_eq "LS-1b two more failed readings each take their diagnosis, three in all, under the cap of three" \
  "0|0|0|0|3" "$LS_RC|$(ls_diags)"
: > "$OP_DIR/count"; ls_diag
expect_eq "LS-2 AC-5.5 a fourth diagnosis within the pass, the cap of 3 spent, is refused (exit 1): no opinion asked, three diagnoses" "1|0|3" \
  "$RC|$(op_count)|$(ls_diags)"
expect_contains "LS-2b …naming the cap" "3 diagnoses, the cap of 3" "$OUT"
ls_read 5 "$S59W_B" "$S59W_C"; LS_SAID="$OUT"
LS_OPEN="$(ls_log | /usr/bin/grep '|ev=ask|key=budget:passes|.*|answers=passes <n>' || :)"
expect_eq "LS-3 AC-15.2 the failed reading past the cap registers (exit 0) and opens one round of the review's passes ask, its one answer passes <n>, the question's own waiver ask holding waive" \
  "0|1|passes <n>|waive" "$RC|$(ls_opens)|$(ls_ans)|$(ls_ans waive:adversarial)"
expect_contains "LS-3c …its question names the diagnosis" "$LS_D1" "$LS_OPEN"
expect_contains "LS-3d …and the open finding" "$(ls_rec 5)#1" "$LS_OPEN"
LS_P1="$(ls_prompt)"
expect_contains "LS-3e …its open round's text names the reading it was put for" "failed again at $(ls_rec 5)," "$LS_P1"
: > "$OP_DIR/count"; ls_diag
expect_eq "LS-4 AC-5.6 before the reply a diagnosis is refused (exit 1): no opinion asked, three diagnoses, the ask unchanged" "1|0|3|1" \
  "$RC|$(op_count)|$(ls_diags)|$(ls_opens)"
expect_eq "LS-4b …the ask printed whole by the reading that opened it, and by its key in the refusal" "1|0|1" \
  "$(/usr/bin/grep -c 'Asked the person (budget:passes): .* Reply "passes <n>"\.' <<< "$LS_SAID")|$(outg -c 'Reply "passes')|$(outg -c 'Still open (budget:passes)')"
ls_add T33 lib/f1.sh "$(ls_rec 5)#1"
expect_eq "LS-5 AC-5.6 a fix of the failed reading's finding is refused (exit 1): nothing born, one unborn event" "1|0|1" \
  "$RC|$(ls_born T33)|$(ls_log | /usr/bin/grep -c '|ev=unborn|row=T33|' || :)"
expect_contains "LS-5b …naming the cap and the ask" "passes are spent" "$OUT"
ls_add T37 lib/f3.sh 'review S2 on'
expect_eq "LS-5c …and of a typed rating, told to name its finding: no second round" "1|0|1|1" \
  "$RC|$(ls_born T37)|$(ls_opens)|$(outg -c 'names no finding, while adversarial is past its cap')"
ls_add T33 lib/f1.sh "$(ls_rec 5)#1"
expect_eq "LS-6 AC-15.2 a second refusal leaves the one round, its answer kept" "1|1|passes <n>" "$RC|$(ls_opens)|$(ls_ans)"
LS_S=record/wave-01-fixture/critic-structure.md; ls_plant "$LS_S" 2026-11-02T00:30:00Z
ls_add T40 lib/s1.sh "$LS_S#1"
expect_eq "LS-7 AC-5.7 a fix of a structure finding is born (exit 0) while adversarial is stopped" "0|1" "$RC|$(ls_born T40)"
LS_H="$S59W_C"; ls_next 6; [ "$RC" = 0 ] || show_out 4
expect_eq "LS-7b AC-15.2 one more failed reading while the round is open registers (exit 0) and leaves that one round open, its answer kept" \
  "0|1|passes <n>" "$RC|$(ls_opens)|$(ls_ans)"
expect_eq "LS-7c …its text the one first put" "$LS_P1" "$(ls_prompt)"
expect_contains "LS-7d …while the reading's own finding stands open where the tick and the release check read findings" \
  "$(ls_rec 6)#1" "$(bash -c '. "$1/proof.sh" || exit 1; proof_findings_standing "$2" "$3"' _ "$SP_SCR/lib" "$PLS" "$RLS" | awk '{ print $1 }')"
ls_add T35 lib/f1.sh "$(ls_rec 6)#1"
expect_eq "LS-8a AC-5.6 a fix of the newer reading's finding is refused (exit 1) and opens no round" "1|0|1" "$RC|$(ls_born T35)|$(ls_opens)"
poke "$RLS" approve raise passes --to 3 --adds 60
expect_eq "LS-8 AC-15.1 the person's one grant, approve raise passes --to 3, is recorded (exit 0) and closes the passes ask" "0|1|" \
  "$RC|$(ls_log | /usr/bin/grep -c '|ev=raise|allowance=passes|from=0|to=3|' || :)|$(ls_ans)"
: > "$OP_DIR/count"; ls_diag; LS_RC="$RC"; ls_add T35 lib/f1.sh "$(ls_rec 6)#1"; LS_RC="$LS_RC|$RC"
ls_next 7; LS_RC="$LS_RC|$RC"; ls_diag; LS_RC="$LS_RC|$RC"; ls_add T41 lib/f1.sh "$(ls_rec 7)#1"; LS_RC="$LS_RC|$RC"
ls_next 8; LS_RC="$LS_RC|$RC"; ls_diag; LS_RC="$LS_RC|$RC"; ls_add T42 lib/f1.sh "$(ls_rec 8)#1"; LS_RC="$LS_RC|$RC"
expect_eq "LS-9 AC-15.1 inside the grant three more passes run: each failed reading, diagnosis and fix taken (exit 0), six diagnoses, three opinions, no round opened" \
  "0|0|0|0|0|0|0|0|6|3|1|" "$LS_RC|$(ls_diags)|$(op_count)|$(ls_opens)|$(ls_ans)"
ls_next 9
expect_eq "LS-10 AC-15.2 with the grant spent the next failed reading registers (exit 0) and opens the passes ask once more, its answer the same after the person's" \
  "0|2|passes <n>" "$RC|$(ls_opens)|$(ls_ans)"
LS_S2=record/wave-01-fixture/critic-structure-2.md; ls_plant "$LS_S2" 2026-11-02T00:40:00Z
for ls_i in 1 2 3 4 5; do fr_diagnosis "rs$ls_i" structure 1 "2026-11-02T00:3${ls_i}:00Z" >> "$LLS"; done; seal_fixture "$PLS" "$LLS"
: > "$OP_DIR/count"
poke "$RLS" diagnose structure 'one writer path' --cause 'each writer drops its own error' --belongs 'lib/s.sh' --missed 'each fix read one writer' --adds 20
expect_eq "LS-11 AC-15.1 the grant is the whole review's: structure, five diagnoses past its three, takes its sixth (exit 0), asked of the opinion once" \
  "0|6|1" "$RC|$(ls_diags structure)|$(op_count)"
LS_S3=record/wave-01-fixture/critic-structure-3.md; ls_plant "$LS_S3" 2099-01-01T00:00:00Z
ls_add T44 lib/s1.sh "$LS_S3#1"
expect_eq "LS-12 AC-15.2 structure past its passes too: its fix is refused (exit 1) and the one passes ask stands, no round of another key" \
  "1|0|2|2" "$RC|$(ls_born T44)|$(ls_opens)|$(ls_log | /usr/bin/grep -c '|ev=ask|.*|answers=passes <n>' || :)"
ls_waivers() { ls_log | /usr/bin/grep -c "|ev=waiver|question=${1:-adversarial}|" || :; }
poke "$RLS" waive adversarial --why 'the person waives it'; LS_RC="$RC|$(ls_waivers)|$(ls_ans waive:adversarial)|$(ls_ans)"
poke "$RLS" waive structure --why 'the person waives it'
expect_eq "LS-13 waive takes each question (exit 0): adversarial's waiver leaves the passes ask while structure is stopped, structure's closes it" \
  "0|1||passes <n>|0|1|" "$LS_RC|$RC|$(ls_waivers structure)|$(ls_ans)"
: > "$OP_DIR/count"; ls_diag; LS_RC="$RC"; LS_OUT="$OUT"
ls_add T34 lib/f1.sh "$(ls_rec 9)#1"
expect_eq "LS-14 after the waiver, a diagnosis and a fix of the newer reading are refused (exit 1 each) and put the ask no second time: no opinion asked, two rounds, none open" \
  "1|1|0|0|2|" "$LS_RC|$RC|$(op_count)|$(ls_born T34)|$(ls_opens)|$(ls_ans)"
expect_regex "LS-14b …the diagnosis's refusal saying the question is waived and the run goes on" \
  'diagnose refused — adversarial is waived: .* Go on: bash [^ ]*/session-poker\.sh tick says what is next\.' "$LS_OUT"
expect_regex "LS-14c …and the fix's" 'task-add refused — adversarial is waived: .* Go on: bash [^ ]*/session-poker\.sh tick says what is next\.' "$OUT"
expect_absent "LS-14d …asking the person nothing" "the person is asked" "$OUT"
ls_next 10
expect_eq "LS-15 a reading that fails after the waiver registers (exit 0) and opens the passes ask again with its answer" \
  "0|3|passes <n>" "$RC|$(ls_opens)|$(ls_ans)"
unbound

section "§LOOP-S1: a fix of a first-severity finding registers whatever the passes; a lower one of the same reading is refused"
# FIXTURE FIDELITY: §LOOP-STOP's world as it ends, adversarial past its passes with the passes ask open; one more failed
# reading registered by proof-add, its first finding rated S1 and its second S2; the real task-add.
# fails-when: the passes refuse the S1 fix (LS1-1), the severity is read before it is set, or of another finding, so the
# S2 fix is born (LS1-2).
bound 120
ls_next 11 2 S1
expect_eq "LS1-0 setup: a failed reading of an S1 and an S2 registers (exit 0) past the passes, the passes ask open" "0|passes <n>" "$RC|$(ls_ans)"
: > "$OP_DIR/count"; ls_add T45 lib/f1.sh "$(ls_rec 11)#1"
expect_eq "LS1-1 AC-15.3 a fix of the S1 is born (exit 0) with the passes spent: one born event, no opinion asked" "0|1|0" \
  "$RC|$(ls_born T45)|$(op_count)"
ls_add T46 lib/f2.sh "$(ls_rec 11)#2"
expect_eq "LS1-2 …while a fix of the reading's S2 is refused (exit 1), nothing born" "1|0" "$RC|$(ls_born T46)"
expect_contains "LS1-2b …naming the spent passes" "passes are spent" "$OUT"
unbound

finish
