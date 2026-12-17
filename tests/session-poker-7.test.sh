#!/bin/bash
# Tests for hooks/session-poker.sh — shard 7, the second part of shard 5: §STANDING, §CLEAR-YES, §SILENT, §AGAIN-ASK,
# §STANDING-APPROVAL, §STANDING-CONTROL, §ACTIVE, §CYCLE, §CLOSE-LINE, §CHAIN-LINEAR, §PAGES-STOP, §QUEUE-STATUS, §DIAGNOSE,
# §LOOP-STOP. Its setup is tests/session-poker-5.prelude.sh, shared with session-poker-5.test.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/session-poker-5.prelude.sh"
section "§STANDING: instruct records a standing instruction in the person's latest message as one event of the run (REQ-6 AC-6.1)"
# fails-when: the verb writes its event with words of its caller's, or writes none, or numbers a second one I1.
RST="$(make_repo standing)"; STG_P="$(s34_plan "$RST" 4)"
ST_LOG="$(run_log "$STG_P")"
st_ev() { /usr/bin/grep -c '|ev=instruct|' "$ST_LOG" 2>/dev/null; }
said_as typed "$RST" 'push as the named account only'
spoke "$RST" instruct; ST_Q="$RC|$(st_ev)"
expect_eq "ST-0 a message with no prefix gives nothing (exit 1): no instruct event" "1|0" "$ST_Q"
said_as typed "$RST" 'instruction: push as the named account only'
spoke "$RST" instruct
expect_eq "ST-1 the words the person typed after \"instruction:\" are given (exit 0): one instruct event, I1, carrying them" "0|1" \
  "$RC|$(/usr/bin/grep -c '|ev=instruct|act=given|id=I1|said=push as the named account only|' "$ST_LOG")"
spoke "$RST" instruct 'words nobody typed'
expect_eq "ST-2 words passed to the verb are its usage error (exit 2), and no event is written" "2|1" "$RC|$(st_ev)"
said_as typed "$RST" 'Instruction: keep each reply under ten lines'
spoke "$RST" instruct
expect_eq "ST-3 a second instruction is I2, beside I1 (exit 0)" "0|2|1" \
  "$RC|$(st_ev)|$(/usr/bin/grep -c '|ev=instruct|act=given|id=I2|said=keep each reply under ten lines|' "$ST_LOG")"
# fails-when: a fate the person ruled by number files no instruction; an instruction is filed on a ruling of an option
# that never granted it; a disposal still takes a decision by --by.
# Each reply is dated after both asks and answers by the decision's name.
ST_T1="I1's fate: 1 lift it, 2 keep it in your own file"
LOG_AT=2026-01-01T10:00:00Z poke "$RST" decisions put D1 "$ST_T1" --holds none --options 2 --grants 2=act:file-I1
LOG_AT=2026-01-01T10:01:00Z poke "$RST" decisions put D2 "I2's fate: 1 lift it, 2 keep it in your own file" --holds none --options 2 --grants 2=act:file-I2
SAID_AT=2030-01-01T00:00:00.000Z said_as typed "$RST" 'D1: 2'; ST_M="$(printf '30000000-0000-4000-8000-%012d' "$SAID_N")"; spoke "$RST" decisions rule D1; ST_R="$RC"
SAID_AT=2030-01-01T00:00:01.000Z said_as typed "$RST" 'D2: 1'; spoke "$RST" decisions rule D2
expect_eq "ST-4 precondition: D1 is ruled 2 and D2 ruled 1 on the person's typed replies (exit 0 each)" "0|0|1|1" \
  "$ST_R|$RC|$(/usr/bin/grep -c "|ev=decision|.*d=D1|.*verb=ruled|" "$ST_LOG")|$(/usr/bin/grep -c "|ev=decision|.*d=D2|.*verb=ruled|" "$ST_LOG")"
poke "$RST" instruct dispose I2 file --by D2; ST_R="$RC"; spoke "$RST" instruct dispose I2 file
expect_eq "ST-5 a disposal no longer takes --by (exit 2), and D2 ruled 1, the option that never named filing I2, files nothing: the disposal asks (exit 1)" "2|1|1|0" \
  "$ST_R|$RC|$(outg -c 'Ask them: Keep instruction I2 in your own file')|$(/usr/bin/grep -c '|ev=instruct|act=disposed|id=I2|' "$ST_LOG")"
spoke "$RST" instruct dispose I1 file
expect_eq "ST-7 instruct dispose I1 file exits 0 on D1's option 2 alone, with no question: one disposal whose said= holds D1's title and the option the person's reply rules, via D1" "0|0|1" \
  "$RC|$(outg -c 'Ask them')|$(/usr/bin/grep -cF "|ev=instruct|act=disposed|id=I1|to=file|said=$ST_T1 — \"2\"|message=$ST_M|via=D1|" "$ST_LOG")"
[ "$RC" = 0 ] || show_out 4
said_as typed "$RST" 'instruction: go on | stop'; spoke "$RST" instruct
expect_eq "ST-8 instruct takes words holding a bar, as ¦" "0|1" "$RC|$(grep -c '|id=I3|said=go on ¦ stop|' "$ST_LOG")"

section "§CLEAR-YES: an act the person starts is taken on their latest message stating it, or on a yes to the one question it opens; any other message takes none"
# fails-when: an act is taken on "thanks, looks good", "don't end the run" or "should we end the run?"; the refusal puts
# no question, or a second one for the same act; the answer its question states is not taken; a stated wording opens a
# question; an act's event names a message that neither states nor answers it; one message drives the act twice.
RCY="$(made_repo clear-yes)"; CYP="$(s34_plan "$RCY" 4)"; CYL="$(run_log "$CYP")"; git -C "$RCY" branch wave/01-fixture
cy_n() { /usr/bin/grep -c "$1" "$CYL" || :; }
cy_acts() { cy_n '|ev=\(instruct\|order\|drop\|abandon\)|\||ev=approval|key=judge|'; }
cy_yes() { case "$1" in yes|*': yes') echo yes ;; esac; }  # <reply> -> yes when it is a plain yes, or one by the ask's name
cy_id() { printf '30000000-0000-4000-8000-%012d' "$SAID_N"; }  # the id said_as gave the last message
# cy_reply -> the reply the last refusal's question states last: a plain yes, or yes by the ask's name
cy_reply() { printf '%s\n' "$OUT" | sed -n 's/.*"\([^"]*\)"\. On their reply.*/\1/p'; }
CY_OUT=""; CY_RC=""; cy() { spoke "$RCY" "$@"; CY_OUT="$CY_OUT$OUT"$'\n'; CY_RC="$CY_RC$RC "; }
said_as typed "$RCY" 'thanks, looks good'
cy end; cy order; cy instruct; cy task-add T5 --drop; cy check-from
expect_eq "CY-1 AC-5.1 end, order, instruct, a drop and check-from on \"thanks, looks good\" are each refused (exit 1), and no act is written" \
  "1 1 1 1 1 |0" "$CY_RC|$(cy_acts)"
CY_Q=""; for q in 'End the run of wave-01-fixture.plan.md?' 'Record "thanks, looks good" as an order' 'Record "thanks, looks good" as a standing instruction' \
  'Drop T5, so it is never built?' 'Judge every landing and the release check from '; do
  CY_Q="$CY_Q$(printf '%s\n' "$CY_OUT" | /usr/bin/grep -c "Ask them: $q.*yes\"\. On their reply")"; done
expect_eq "CY-2 AC-5.2 …each refusal puts one question stating its act, which a yes answers" "11111" "$CY_Q"
said_as typed "$RCY" "don't end the run"; spoke "$RCY" end; CY_D="$RC"; said_as typed "$RCY" 'should we end the run?'; spoke "$RCY" end
expect_eq "CY-3 AC-5.4 \"don't end the run\" and \"should we end the run?\" end nothing (exit 1 each), the act asked once" \
  "1 1|1|0" "$CY_D $RC|$(cy_n '|ev=ask|key=act:end|')|$(cy_n '|ev=abandon|')"
spoke "$RCY" task-add T5 --drop; CY_A="$(cy_reply)"; SAID_AT=2030-01-01T00:00:00.000Z said_as typed "$RCY" "$CY_A"; CY_ID="$(cy_id)"
spoke "$RCY" task-add T5 --drop
expect_eq "CY-4 AC-5.2 AC-5.5 the answer its question states, typed after it, drops T5 (exit 0): the drop and the ask's close name that message" \
  "yes|0|1|1" "$(cy_yes "$CY_A")|$RC|$(cy_n "|ev=drop|row=T5|why=$CY_A|message=$CY_ID|session=$SID|")|$(cy_n "|ev=ask|key=act:drop-T5|.*reply=task-add|message=$CY_ID|")"
said_as typed "$RCY" 'check from here'; CY_ID="$(cy_id)"; CY_OUT=""; CY_RC=""; cy check-from
expect_eq "CY-5 AC-5.3 AC-5.5 \"check from here\" moves the judge (exit 0) with no question, the approval naming the message" \
  "0 |1|0" "$CY_RC|$(cy_n "|ev=approval|key=judge|.*|said=check from here|message=$CY_ID|session=$SID|")|$(printf '%s' "$CY_OUT" | /usr/bin/grep -c 'Ask them')"
spoke "$RCY" check-from
expect_eq "CY-6 …the message used, the same act run again is asked (exit 1), and the judge moved once" "1|1" "$RC|$(cy_n '|ev=approval|key=judge|')"
CY_OUT=""; CY_RC=""
said_as typed "$RCY" $'Order:  hold\tthe suites'; CY_O="$(cy_id)"; cy order
said_as typed "$RCY" 'lift the order'; CY_L="$(cy_id)"; cy order lift
said_as typed "$RCY" 'instruction: keep each reply short'; CY_I="$(cy_id)"; cy instruct
said_as typed "$RCY" 'Lift I1.'; CY_IL="$(cy_id)"; cy instruct lift I1
expect_eq "CY-7 AC-5.3 an order and an instruction typed after their prefix, and the wordings of their lifts, are each taken (exit 0) with no question" \
  "0 0 0 0 |0" "$CY_RC|$(printf '%s' "$CY_OUT" | /usr/bin/grep -c 'Ask them')"
expect_eq "CY-7b AC-5.5 …each event holds the words it rests on and that message's id: the order's and instruction's own words, the lifts' wordings" "1 1 1 1" \
  "$(cy_n "|ev=order|act=given|said=hold the suites|message=$CY_O|") $(cy_n "|ev=order|act=lifted|said=lift the order|message=$CY_L|") $(cy_n "|ev=instruct|act=given|id=I1|said=keep each reply short|message=$CY_I|") $(cy_n "|ev=instruct|act=lifted|id=I1|said=Lift I1.|message=$CY_IL|")"
said_as typed "$RCY" 'hold every suite until I say'; spoke "$RCY" order; CY_A="$(cy_reply)"; CY_R="$RC"
expect_eq "CY-8 a message with no prefix is refused as an order (exit 1), the question quoting it" "1|1" \
  "$CY_R|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'Ask them: Record "hold every suite until I say" as an order')"
SAID_AT=2030-01-01T00:01:00.000Z said_as typed "$RCY" "$CY_A"; CY_ID="$(cy_id)"; spoke "$RCY" order
expect_eq "CY-8b AC-5.2 AC-5.5 …its yes records the quoted words as the order (exit 0), naming the yes" "yes|0|1|1" \
  "$(cy_yes "$CY_A")|$RC|$(cy_n "|ev=order|act=given|said=hold every suite until I say|message=$CY_ID|")|$(cy_n "|ev=ask|key=act:give-order|.*reply=order|message=$CY_ID|")"
said_as typed "$RCY" 'End the run.'; CY_ID="$(cy_id)"; spoke "$RCY" end
expect_eq "CY-9 AC-5.3 \"End the run.\" ends it (exit 0): the hand end and the abandon each name the message" "0|1|1" \
  "$RC|$(cy_n "|ev=hand|what=end|.*message=$CY_ID|session=$SID|.*why=End the run.|")|$(cy_n "|ev=abandon|said=End the run.|message=$CY_ID|session=$SID|")"
CY_U=""; for a in 'end words' 'order words' 'task-add T5 --drop words' 'instruct lift I1 words'; do
  # shellcheck disable=SC2086  # each case's words split as the verb's operands
  spoke "$RCY" $a; CY_U="$CY_U$RC "; done
spoke "$RCY" check-from 'the person said so'; CY_U="$CY_U$RC "
expect_eq "CY-10 an act passed words is its usage error (exit 2) and writes nothing" "2 2 2 2 2 |2" \
  "$CY_U|$(cy_n '|ev=order|act=given|')"
RAN="$(made_repo act-unread)"; ANP="$(s34_plan "$RAN" 4)"; spoke "$RAN" end
expect_eq "CY-11 with no transcript to read, end is refused (exit 1) saying no message was read, and no end is written" "1|1|0" \
  "$RC|$(outg -c 'no message the person typed')|$(/usr/bin/grep -c '|ev=abandon|' "$(run_log "$ANP")")"

section "§SILENT: no verb that records an answer prints the person's words; an act on words stating none asks, quoting them only to record them as an order or an instruction"
# fails-when: a recorder, or its refusal, prints the message it read on stdout or stderr; an act on such words is taken,
# or opens no ask; the question of an act that records no words of theirs quotes them.
RSL="$(made_repo silent)"; SLP="$(s34_plan "$RSL" 4)"; SLL="$(run_log "$SLP")"; git -C "$RSL" branch wave/01-fixture
LOG_AT=2026-01-01T10:00:00Z poke "$RSL" decisions put D1 'the first' --holds none --options 2
SL_W='zebra-17 hold on, I do not understand'; SAID_AT=2030-01-01T00:00:00.000Z said_as typed "$RSL" "$SL_W"
sl_asks() { /usr/bin/grep -c '|ev=ask|' "$SLL"; }
SL_OUT=""; SL_RC=""; sl() { spoke "$RSL" "$@"; SL_OUT="$SL_OUT$OUT"; SL_RC="$SL_RC$RC "; }
sl approve plan; sl approve D1; sl decisions rule D1; sl waive evidence; sl waive AC-1.1; sl reply; sl approve raise fix-cap --adds 5
SL_A="$(sl_asks)"; SL_RC=""
sl task-add T5 --drop; sl check-from; sl end
SL_Q=""; spoke "$RSL" instruct; SL_Q="$SL_Q$OUT"$'\n'; SL_RC="$SL_RC$RC "; spoke "$RSL" order; SL_Q="$SL_Q$OUT"$'\n'; SL_RC="$SL_RC$RC "
expect_eq "SL-1 a drop, check-from, end, instruct and order on it are refused (exit 1), each opening its ask; asks stood open before them" "1 1 1 1 1 |$((SL_A + 5))|yes" \
  "$SL_RC|$(sl_asks)|$([ "$SL_A" -gt 0 ] && echo yes)"
expect_eq "SL-2 the run's log holds the person's words, so the search below can find them" "yes" \
  "$([ "$(/usr/bin/grep -c zebra-17 "$SLL")" -gt 0 ] && echo yes)"
expect_eq "SL-3 …no line any answer's verb, refusal, or the drop's, check-from's or end's question printed holds them; the instruction's and the order's questions quote them" "0|2" \
  "$(printf '%s\n' "$SL_OUT" | /usr/bin/grep -c zebra-17)|$(printf '%s\n' "$SL_Q" | /usr/bin/grep -c "Ask them: Record \"$SL_W\" as ")"

section "§AGAIN-ASK: a deferral carried a second time is an ask the Step 1 card opens and the person's reply answers"
# fails-when: the card reads words from the requirements file's again: line, opens no ask, renders before the reply,
# or leaves the ask open once the reply is read.
RAG="$(make_repo again-ask)"; AGP="$(s34_plan "$RAG" 1)"; AGL="$(run_log "$AGP")"
AGR="$RAG/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md"; mkdir -p "$RAG/.bionic/docs/record/w0"
printf '## Deferrals\n\ndeferred: r/n.md#q-1 2 reach "t" stated="-" from=wz\n' > "$RAG/.bionic/docs/record/w0/continuation.md"
ag_req() { printf '%s\n' '# requirements' '' '## Goal' '' 'A goal.' '' '## Not Doing' '' '- Nothing.' '' \
  '## Requirements and acceptance criteria' '' '### REQ-1 — one' '' 'It holds.' '' 'provenance: user 2026-10-13 "do it"' \
  '- AC-1.1 the criterion. Fails when: it does not hold.' '' '## Inherited deferrals' '' "again: r/n.md#q-1${1:-}" > "$AGR"; }
ag_req
ag_card() { AG_OUT="$(cd "$RAG" && env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_CONFIG_DIR="$SAID_CFG" BIONIC_NOW_EPOCH=1767261600 bash "$SP_SCR/card.sh" step1 "$AGR" 2>&1)"; AG_RC=$?; }
ag_ask() { /usr/bin/grep -c "|ev=ask|key=again:r:n.md:q-1|$1" "$AGL" 2>/dev/null || :; }
ag_card
expect_eq "AG-1 the twice-carried deferral with no reply: the card refuses (exit 2), naming the ask and its answer, and opens it once" \
  "2|1|1" "$AG_RC|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -c 'again:r:n.md:q-1.*carry r/n.md#q-1 again')|$(ag_ask '.*answers=carry r/n.md#q-1 again')"
ag_card
expect_eq "AG-2 drawn again with no reply, still refused, the ask still the one round" "2|1" "$AG_RC|$(ag_ask '.*answers=')"
said_as typed "$RAG" 'carry r/n.md#q-1 again'; ag_card
expect_eq "AG-3 on the person's reply the card renders (exit 0) and closes the ask naming the message" "0|1" \
  "$AG_RC|$(ag_ask '.*reply=card.sh step1|message=[0-9a-f-]*|')"
[ "$AG_RC" = 0 ] || printf '%s\n' "$AG_OUT" | tail -3
ag_req ' said="carry it"'; ag_card
expect_eq "AG-4 an again: line holding words is no line of the shape: refused (exit 2), naming it as no disposal" "2|1|1" \
  "$AG_RC|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -c 'again: r/n.md#q-1 said=')|$(printf '%s\n' "$AG_OUT" | /usr/bin/grep -c 'a disposal names a deferral')"

section "§STANDING-APPROVAL: an early yes is asked, recorded on the person's answer and lifted on it; a closed run's stands in no next run (REQ-2)"
# fails-when: no reader of the answer (SA1b); every log read (SA5b); owed_standing answering with the kept state unusable,
# or a key used twice listed twice. What an early yes covers is session-poker-3.test.sh §EARLY-YES.
SAR="$(make_repo standing-approval)"; SAP="$(s34_plan "$SAR" 4)"; SAL="$(run_log "$SAP")"
ta_put "$SAP" "| T6 | 4 | build | deploy the web | approval:deploy-web | 30 | REQ-1 | web.sh | — |
| T7 | 4 | build | deploy the database | approval:deploy-db | 30 | REQ-1 | db.sh | — |"
sa_n() { /usr/bin/grep -c "$1" "$SAL"; }
sa_reg() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_standing "$2"' _ "$SP_SCR/lib" "$1" | cut -f1,2${2:+,$2} | sed 's/@[0-9-]*//g' | tr '\t\n' ' ;'; }
sa_put() { BIONIC_NOW_EPOCH=1767261720 poke "$SAR" standing "$@"; }
sa_ap() { spoke "$SAR" approve "standing.$1"; }
sa_ok() { said_as typed "$SAR" approved; sa_ap "$@"; }
said_as typed "$SAR" 'Yes, let the deploy rows through.'; sa_put give 'approval:deploy-web'
expect_eq "SA1 give asks, naming the approval and its task" "0|1" "$RC|$(sa_n '|key=approve:standing.1|.*|prompt=[^|]*approval deploy-web, which T6 waits on')"
sa_ap 1; SA_B="$RC|$(outg -c 'no answer to approve:standing.1 yet')"
expect_eq "SA1b a message that is no stated answer records nothing" "1|1|0" "$SA_B|$(sa_n '|ev=approval|key=standing')"
sa_ok 1
expect_eq "SA1c the answer after it records it, with its message" "0|1|standing.1 approval:deploy-web;" \
  "$RC|$(sa_n '|key=standing.1|by='"$GIT_AUTHOR_NAME"'|scope=approval:deploy-web|covers=deploy-web:T6:[0-9.]*|said=approved|message=30000000-')|$(sa_reg "$SAP")"
sa_put give 'approval:deploy-db'; sa_ok 2; sa_put lift 1; SA_L="$RC|$(sa_reg "$SAP")"
sa_ok 1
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

section "§STANDING-CONTROL: a control byte in a typed word is recorded as a space, so no typed byte splits the kept state"
# fails-when: log_append passes a control byte through (SA-RS2), or folds it in said= alone (SA-RS2: the waiver's, the
# hand act's, the drop's and the finding's words each hold one).
RS_B=$'\036'; RSR="$(make_repo standing-rs)"; RSP="$(s34_plan "$RSR" 4)"; git -C "$RSR" commit -q --allow-empty -m base >/dev/null 2>&1; git -C "$RSR" branch wave/01-fixture >/dev/null 2>&1; RSL="$(run_log "$RSP")"
RS_LIB="$SP_SCR/lib"
rs_n() { /usr/bin/grep -c "$1" "$RSL" || true; }
rs_dump() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; owed_standing "$2"' _ "$RS_LIB" "$1"; }  # <plan> -> the standing answer, in a fresh process
ta_put "$RSP" '| T6 | 4 | build | deploy the web | approval:deploy-web | 30 | REQ-1 | web.sh | — |'
BIONIC_NOW_EPOCH=1767261720 poke "$RSR" standing give 'approval:deploy-web'
said_as typed "$RSR" approved; spoke "$RSR" approve standing.1
expect_eq "SA-RS the approval exits 0 and is in the log" "0|1" "$RC|$(rs_n '|key=standing.1|by='"$GIT_AUTHOR_NAME"'|scope=approval:deploy-web|covers=[^|]*|said=approved|')"
expect_eq "SA-RS1 …and it is listed (the extractor reads it)" "standing.1 approval:deploy-web;" \
  "$(rs_dump "$RSP" | tail -n 1 | cut -f1,2 | tr '\t\n' ' ;')"

# SA-RS2: the same for each other typed value the log keeps, each given with 0x1E. Each count of 0x1E stays beside the
# line it read, so the zero is read through an extractor that found the line. The waiver is the stated answer to its ask.
spoke "$RSR" waive adversarial; SAID_AT=2099-01-01T00:00:00.000Z said_as typed "$RSR" waive
spoke "$RSR" waive adversarial; RS_W="$RC"; RS_WOUT="$OUT"
SAID_AT=2099-01-01T00:00:01.000Z said_as typed "$RSR" "drop${RS_B}T5"
spoke "$RSR" task-add T5 --drop; RS_D="$RC"
bash -c '. "$1/owed.sh" >/dev/null 2>&1; bionic_need line.sh line_hand_event && line_hand_event "$2" amend "$3"' _ "$RS_LIB" "$RSP" "an amend${RS_B}for a reason"; RS_H="$?"
bash -c '. "$1/proof.sh" >/dev/null 2>&1; proof_finding_event "$2" "ref=rec#1" to=defer "title=$3"' _ "$RS_LIB" "$RSP" "A title${RS_B}of a finding"; RS_F="$?"
expect_eq "SA-RS2a each act exits 0: the waiver, the drop, the hand act, the finding" "0 0 0 0" "$RS_W $RS_D $RS_H $RS_F"
[ "$RS_W" = 0 ] || printf '%s\n' "$RS_WOUT" | head -3
expect_eq "SA-RS2b …and each is in the log with a space where the byte was: waiver, drop, hand act, finding" "1 1 1 1" \
  "$(rs_n '|ev=waiver|question=adversarial|.*|said=waive|') $(rs_n '|ev=drop|row=T5|why=drop T5|') $(rs_n '|what=amend|why=an amend for a reason|') $(rs_n '|ev=finding|ref=rec#1|to=defer|title=A title of a finding|')"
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

section "§CYCLE: a dependency cycle among open rows is a close that could not be forecast, the same on the sheet, the card, the tick and the decision wait line, and the card refuses a sheet that says no task is open while tasks are left (REQ-27 AC-27.1, AC-27.2, AC-27.3)"
# T1 and T2 pending, each waiting on the other.
# fails-when: the chain reader drops the scheduler's cycle answer, so the sheet, the card, the tick or the wait line
# reads an empty chain as no task open and forecasts a close (CY-1 to CY-4); the card draws a sheet whose chain says no
# task is open while its work.left counts tasks (CY-5).
CY="$(made_repo cycle)"; git -C "$CY" branch -M main
CY_P="$(vc_plan "$CY" \
  "| T1 | 4 | build | the first of the pair | implementor | T2, approval:D4 | 30 | REQ-1 | lib/a.sh | pending | — | — |" \
  "| T2 | 4 | build | the second of the pair | implementor | T1 | 30 | REQ-1 | lib/b.sh | pending | — | — |")"
vc_15 "$CY" "$CY_P"; new_roster "$CY"
mkdir -p "$CY/.bionic/docs/record/wave-01-fixture"; printf '# design ledger\n' > "$CY/.bionic/docs/record/wave-01-fixture/design-ledger.md"
CY_CARD="$SP_SCR/card.sh"
cy_m() { printf '%s\n' "$1" | sed -n "s/^$2: \(.*\) — .*/\1/p" | head -1; }
poke "$CY" sitrep; CY_SHEET="$OUT"; printf '%s\n' "$CY_SHEET" > "$TMPROOT/cy-sheet"
expect_eq "CY-0 precondition: the sitrep prints the sheet with both rows left" "0|2 tasks, 60 min" "$RC|$(cy_m "$CY_SHEET" work.left)"
expect_eq "CY-1 (AC-27.1) the sheet's chain names the cycle and predicts no close" \
  "unknown: a cycle among T1,T2|-" "$(cy_m "$CY_SHEET" close.chain)|$(cy_m "$CY_SHEET" close.predicted)"
expect_contains "CY-1b …its basis says the chain is unknown, naming the rows" "basis: the chain is unknown: a cycle among T1,T2" \
  "$(printf '%s\n' "$CY_SHEET" | /usr/bin/grep '^close\.predicted: ')"
CY_J="$(printf 'purpose: the run ships its rows; on course\ncall: Nothing is owed: let the build land.\ngrade: B\npoint: The run moved through its own commands to this state.\nclose: No close predicted yet, if the next command lands first time.\n')"
CY_CARD_OUT="$(bash "$CY_CARD" sitrep "$TMPROOT/cy-sheet" <<< "$CY_J" 2>&1)"; CY_CARD_RC=$?
expect_eq "CY-2 (AC-27.1) the card draws (exit 0), predicts no close and names the cycle as the chain left" "0|1|1" \
  "$CY_CARD_RC|$(printf '%s\n' "$CY_CARD_OUT" | /usr/bin/grep -c 'No close is predicted yet\.')|$(printf '%s\n' "$CY_CARD_OUT" | /usr/bin/grep -c 'The chain left is unknown: a cycle among T1,T2\.')"
expect_eq "CY-2b …and its Blocked on you row is None alone: an unknown chain names no row as the event to land" "1" \
  "$(printf '%s\n' "$CY_CARD_OUT" | /usr/bin/grep -A1 -x '  Blocked on you' | /usr/bin/grep -cx '    • None')"
forget_digest "$CY"; poke "$CY" tick; CY_TICK="$OUT"
expect_eq "CY-3 (AC-27.1) the tick says the chain is unknown, naming the cycle, and its status line forecasts no close time" \
  "1|1" "$(printf '%s\n' "$CY_TICK" | /usr/bin/grep -c 'CHAIN unknown — a cycle among T1,T2')|$(printf '%s\n' "$CY_TICK" | /usr/bin/grep -c '^poker: sitrep .* · close unknown: a cycle among T1,T2$')"
poke "$CY" decisions put D4 'the pair' T1 --options 2; CY_WAIT="$(outg '^wait: ')"
expect_eq "CY-4 (AC-27.1) the decision wait line says the close is unknown, naming the cycle, and never that it holds or moves" \
  "1|0" "$(printf '%s\n' "$CY_WAIT" | /usr/bin/grep -c '^wait: The predicted close is unknown: a cycle among T1,T2\.')|$(printf '%s\n' "$CY_WAIT" | /usr/bin/grep -c 'close holds\|close moves')"
expect_eq "CY-4b (AC-27.2) none of the four says no task is open (CY-1 to CY-4 read each non-empty)" "0" \
  "$(printf '%s\n' "$CY_SHEET" "$CY_CARD_OUT" "$CY_TICK" "$CY_WAIT" | /usr/bin/grep -c 'no task is open')"
# A sheet the fixture builds line by line in the sheet's own form, with a chain that says no task is open.
cy_sheet() {  # <work.left count> -> a sheet file
  { printf 'sheet/v1\n'
    printf '%s: %s — the tasks neither landed nor dropped · unit: count, sized minutes · source: the remaining rows\n' work.left "$1 tasks, 60 min"
    printf '%s: %s — the longest run of tasks left · unit: task labels, sized minutes · source: the open rows\n' close.chain "none: no task is open"
    printf '%s: %s — when the run is expected to end · unit: local time · basis: no task is open; nothing is left to forecast\n' close.predicted "15:00"
  } > "$TMPROOT/cy-sheet-$1"; printf '%s' "$TMPROOT/cy-sheet-$1"
}
CY_R2="$(bash "$CY_CARD" sitrep "$(cy_sheet 2)" <<< "$CY_J" 2>&1)"; CY_R2_RC=$?
CY_R0="$(bash "$CY_CARD" sitrep "$(cy_sheet 0)" <<< "$CY_J" 2>&1)"; CY_R0_RC=$?
expect_eq "CY-5 (AC-27.3) the card refuses a sheet whose chain says no task is open while work.left is 2: exit 64, naming both" \
  "64|1" "$CY_R2_RC|$(printf '%s\n' "$CY_R2" | /usr/bin/grep -c '^card\.sh: sitrep sheet refused: close\.chain says no task is open while work\.left is 2$')"
expect_eq "CY-5b …the same sheet with work.left 0 is not refused so (exit not 64, no such line)" "yes|0" \
  "$([ "$CY_R0_RC" -ne 64 ] && echo yes)|$(printf '%s\n' "$CY_R0" | /usr/bin/grep -c 'sitrep sheet refused')"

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

section "§PAGES-STOP: the decision page, the review step's page and the severity page tell the orchestrator no stop at the cap or at a count of fixes"
# fails-when: a page says a count of fixes stops the run. What a raise carries is the decision page's alone, held by
# scale-profile.test.sh §WHOSE-CALL.
PG_ROOT="${BIONIC_HOOKS_DIR}/.."
for pg in skills/decision/SKILL.md skills/canonical-sdlc/steps/6.md payload/context/severity.md; do
  PG_TEXT="$(cat "$PG_ROOT/$pg")"
  expect_contains "PG-1 $pg reads, and names the section that says whose call a fix is" "Whose call it is" "$PG_TEXT"
  expect_absent "PG-1b $pg does not say a count of fixes stops the run" "stop the run" "$PG_TEXT"
  expect_absent "PG-1c $pg does not say three fixes on one component stop anything" "Three fixes on one component" "$PG_TEXT"
done
bash "$PG_ROOT/agents-src/render.sh" --check > "$TMPROOT/pg-render.out" 2>&1
expect_eq "PG-2 the committed pages match a fresh render (exit 0)" "0" "$?"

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
qs_ev verdict row=T2 "commit=$QS_C" suite=a.test.sh result=green log=-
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
  "T2 in its landing, 1 of 3 suites green|T3 queued behind 4/2|T4 queued behind 4/3" \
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
# fix is born while one is owed (DG-3c).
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
dg_diag --missed 'each fix read one writer'
DG_ID="$(printf '%s\n' "$OUT" | sed -n 's/^poker: diagnose — \(r[^ ]*\) .*/\1/p')"
DG_L="$(dg_log | /usr/bin/grep "|ev=ruling|id=$DG_ID|" || :)"
DG_O="$(dg_log | /usr/bin/grep '|ev=opinion|.*|answer=pass|' | sed -n 's/^run\/v1|ev=opinion|id=\(o[^|]*\)|.*/\1/p' | tail -1)"
expect_eq "DG-5 AC-5.3 the opinion passing: the diagnosis is recorded (exit 0), the opinion asked once" "0|1|2" "$RC|$(op_count)|$(dg_calls)"
expect_regex "DG-5b …one call of no writer, holding its question, cause, where it belongs, what was missed, its minutes, the opinion's id and answer" \
  "\|row=\|writer=-\|question=adversarial\|recorded=[0-9]+\|cause=each writer drops its own error\|belongs=lib/f.sh\|missed=each fix read one writer\|adds=20\|opinion=$DG_O\|answer=pass\|by=diagnosis\|text=the writers share one error path\|" "$DG_L"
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
unbound


section "§LOOP-STOP: past the cap of three passes a question takes no diagnosis and no fix, its waive ask opens once with two answers, and the rest of the run carries on"
# FIXTURE FIDELITY: §59's world at Step 4 and the reviewer w-crit dealt adversarial; each
# adversarial reading registered by proof-add, the structure reading planted; the real verbs, the stub claude above and
# replies typed into the session's record; the commit wall's and the release card's openers called with their operands.
# fails-when: the cap is under three, so the second diagnosis is refused (LS-1b); a fourth diagnosis is taken (LS-2); the failed reading past the cap opens no ask, a
# second, or one without both answers, the diagnosis or the finding (LS-3); a diagnosis or a fix of the question is
# taken before the reply (LS-4, LS-5); a refusal or another opener opens a second round (LS-6); the stop holds a fix of
# another question (LS-7); a further failed reading closes the open round unanswered and puts it again (LS-7b, LS-7c);
# another pass admits no diagnosis, or two (LS-8, LS-9); a refusal after the person's answer puts the ask again for a
# reading registered before that answer (LS-8a3, LS-9, LS-14); the ask does not open again at the next failure (LS-11,
# LS-15); a waive answer admits a diagnosis (LS-12); another pass is taken as a waiver, or waive is not (LS-8a, LS-13);
# a refusal after the waiver does not say the question is waived (LS-14b, LS-14c); a typed rating's fix is born (LS-5c).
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
ls_read() {  # <n> <from> <to> -> OUT, RC: the n-th adversarial reading, failed with one finding, registered by proof-add
  fr_record "$2" "$3" adversarial fail piece 1 > "$RLS/.bionic/docs/$(ls_rec "$1")"
  bash -c '. "$1/log.sh" && RUN_LOG="$2" log_append dispatch row=T6 name=w-crit brief=b sum=s' _ "$SP_SCR/lib" "$LLS"
  poke "$RLS" proof-add review "$(ls_rec "$1")" --question adversarial --reader w-crit
}
ls_add() { ta_add "$RLS" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "$2" --born "$3"; }
ls_diag() { spoke "$RLS" diagnose adversarial 'the writers share one error path' --cause 'each writer drops its own error' \
  --belongs 'lib/f.sh' --missed 'each fix read one writer' --adds 20; }
ls_diags() { ls_log | /usr/bin/grep -c '|ev=ruling|.*|by=diagnosis|' || :; }
ls_born() { ls_log | /usr/bin/grep -c "|ev=born|row=$1|" || :; }
ls_cap_opens() { ls_log | /usr/bin/grep -c '|ev=ask|key=waive:adversarial|.*|answers=another pass;waive' || :; }
ls_answers() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_answers_of waive:adversarial' _ "$SP_SCR/lib" "$RLS" "$PLS" | paste -sd';' -; }
ls_prompt() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_list' _ "$SP_SCR/lib" "$RLS" "$PLS" | awk -F'\t' '$1 == "waive:adversarial" { print $4 }'; }
ls_loops() { ls_log | /usr/bin/grep -cE '\|ev=ask\|key=waive:adversarial\|(.*\|)?reply=loop' || :; }
ls_opener() { bash -c '. "$1/owed.sh" >/dev/null 2>&1; OWED_ROOT="$2" OWED_PLAN="$3" owed_open --answers "$4" waive:adversarial "$5" "$6"' _ "$SP_SCR/lib" "$RLS" "$PLS" "$@"; }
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
ls_read 5 "$S59W_B" "$S59W_C"
LS_OPEN="$(ls_log | /usr/bin/grep '|ev=ask|key=waive:adversarial|.*|answers=another pass;waive' || :)"
expect_eq "LS-3 AC-5.6 the third failed reading, past the cap, registers (exit 0) and opens one round of its waive ask, its two answers another pass and waive" \
  "0|1|another pass;waive" "$RC|$(ls_cap_opens)|$(ls_answers)"
expect_eq "LS-3b …the round open before it closed by the loop, with no answer and no message" "1|0" \
  "$(ls_loops)|$(ls_log | /usr/bin/grep -E '\|ev=ask\|key=waive:adversarial\|(.*\|)?reply=loop' | /usr/bin/grep -c 'message=' || :)"
expect_contains "LS-3c …its question names the diagnosis" "$LS_D1" "$LS_OPEN"
expect_contains "LS-3d …and the open finding" "$(ls_rec 5)#1" "$LS_OPEN"
LS_P1="$(ls_prompt)"
expect_contains "LS-3e …its open round's text names the reading it was put for" "failed again at $(ls_rec 5)," "$LS_P1"
SAID_AT=2030-01-01T00:00:00.000Z said_as typed "$RLS" 'carry on'
: > "$OP_DIR/count"; ls_diag
expect_eq "LS-4 AC-5.6 before the reply a diagnosis is refused (exit 1): no opinion asked, three diagnoses, the ask unchanged" "1|0|3|1" \
  "$RC|$(op_count)|$(ls_diags)|$(ls_cap_opens)"
expect_contains "LS-4b …saying how the person answers" 'Reply "another pass" or "waive".' "$OUT"
ls_add T33 lib/f1.sh "$(ls_rec 5)#1"
expect_eq "LS-5 AC-5.6 a fix of the failed reading's finding is refused (exit 1): nothing born, one unborn event" "1|0|1" \
  "$RC|$(ls_born T33)|$(ls_log | /usr/bin/grep -c '|ev=unborn|row=T33|' || :)"
expect_contains "LS-5b …naming the cap and the ask" "past its cap" "$OUT"
ls_add T37 lib/f3.sh 'review S2 on'
expect_eq "LS-5c …and of a typed rating, told to name its finding: no second round" "1|0|1|1" \
  "$RC|$(ls_born T37)|$(ls_cap_opens)|$(outg -c 'names no finding, while adversarial is past its cap')"
ls_add T33 lib/f1.sh "$(ls_rec 5)#1"; LS_RC="$RC"
ls_opener waive "waiver: adversarial" "commit refused — adversarial: the newest review is result=fail"; LS_RC="$LS_RC|$?"
ls_opener "1;waive;withhold" "waive: adversarial" "poker: adversarial is decision 1 on the release approval card"; LS_RC="$LS_RC|$?"
expect_eq "LS-6 AC-5.6 a second refusal, the commit wall's opener and the release card's leave the one round, its answers kept" \
  "1|0|0|1|another pass;waive" "$LS_RC|$(ls_cap_opens)|$(ls_answers)"
LS_S=record/wave-01-fixture/critic-structure.md
fr_record "$S59W_B" "$S59W_C" structure fail piece 1 > "$RLS/.bionic/docs/$LS_S"
printf '%s\n' "$(fr_proof "$S59W_C" "$LS_S" structure fail piece 2026-11-02T00:30:00Z)" >> "$LLS"; seal_fixture "$PLS" "$LLS"
ls_add T40 lib/s1.sh "$LS_S#1"
expect_eq "LS-7 AC-5.7 a fix of a structure finding is born (exit 0) while adversarial is stopped" "0|1" "$RC|$(ls_born T40)"
( printf 'C2\n' >> "$LS_WT/a.sh" && git -C "$LS_WT" commit -qam "landing C2" ) >/dev/null 2>&1
ls_read 6 "$S59W_C" "$(git -C "$LS_WT" rev-parse HEAD)"; [ "$RC" = 0 ] || show_out 4
expect_eq "LS-7b AC-5.6 one more failed reading while the round at the cap is open registers (exit 0) and leaves that one round open, unanswered, its answers kept" \
  "0|1|1|another pass;waive" "$RC|$(ls_cap_opens)|$(ls_loops)|$(ls_answers)"
expect_eq "LS-7c …its text the one first put" "$LS_P1" "$(ls_prompt)"
expect_contains "LS-7d …while the reading's own finding stands open where the tick and the release check read findings" \
  "$(ls_rec 6)#1" "$(bash -c '. "$1/proof.sh" || exit 1; proof_findings_standing "$2" "$3"' _ "$SP_SCR/lib" "$PLS" "$RLS" | awk '{ print $1 }')"
SAID_AT=2030-01-01T00:00:30.000Z said_as typed "$RLS" 'another pass'; LS_M="30000000-0000-4000-8000-$(printf '%012d' "$SAID_N")"
ls_waivers() { ls_log | /usr/bin/grep -c '|ev=waiver|question=adversarial|' || :; }
spoke "$RLS" waive adversarial
expect_eq "LS-8a the person's another pass waives nothing: waive is refused (exit 1), no waiver event, the round open with both answers" \
  "1|0|another pass;waive" "$RC|$(ls_waivers)|$(ls_answers)"
expect_contains "LS-8a2 …naming the verb that acts on it" "session-poker.sh diagnose adversarial" "$OUT"
ls_add T35 lib/f1.sh "$(ls_rec 6)#1"
expect_eq "LS-8a3 after the another pass, a fix of the newer reading's finding is refused (exit 1) before the diagnosis and opens no round: the one, open, its answers kept" \
  "1|0|1|another pass;waive" "$RC|$(ls_born T35)|$(ls_cap_opens)|$(ls_answers)"
: > "$OP_DIR/count"; ls_diag
expect_eq "LS-8 the person's another pass admits the diagnosis (exit 0), asked of the second opinion once" "0|1|4" "$RC|$(op_count)|$(ls_diags)"
expect_eq "LS-8b …and closes the round by the diagnosis, naming the message" "1" \
  "$(ls_log | /usr/bin/grep -c "|ev=ask|key=waive:adversarial|.*|reply=diagnose|message=$LS_M" || :)"
ls_diag
expect_eq "LS-9 another pass admits one diagnosis and no more: the next is refused (exit 1), opening no round" "1|4|1|" \
  "$RC|$(ls_diags)|$(ls_cap_opens)|$(ls_answers)"
ls_add T33 lib/f1.sh "$(ls_rec 5)#1"
expect_eq "LS-10 the fix of the failed reading's finding is born now (exit 0)" "0|1" "$RC|$(ls_born T33)"
( printf 'D\n' >> "$LS_WT/a.sh" && git -C "$LS_WT" commit -qam "landing D" ) >/dev/null 2>&1
ls_read 7 "$S59W_C" "$(git -C "$LS_WT" rev-parse HEAD)"
expect_eq "LS-11 the next failed reading, past the cap again, opens the ask at the cap again with both answers" "0|2|another pass;waive" \
  "$RC|$(ls_cap_opens)|$(ls_answers)"
LS_H="$(git -C "$LS_WT" rev-parse HEAD)"
( printf 'E\n' >> "$LS_WT/a.sh" && git -C "$LS_WT" commit -qam "landing E" ) >/dev/null 2>&1
ls_read 8 "$LS_H" "$(git -C "$LS_WT" rev-parse HEAD)"; LS_RC="$RC"
SAID_AT=2030-01-01T00:01:00.000Z said_as typed "$RLS" 'waive'
ls_diag
expect_eq "LS-12 one more failed reading registered (exit 0) before the reply, the person's waive admits no diagnosis (exit 1): the count stays, the round open" \
  "0|1|4|2|another pass;waive" "$LS_RC|$RC|$(ls_diags)|$(ls_cap_opens)|$(ls_answers)"
expect_contains "LS-12b …naming the verb that acts on it" "session-poker.sh waive adversarial" "$OUT"
spoke "$RLS" waive adversarial
expect_eq "LS-13 the same waive, unspent, waives the question (exit 0): one waiver event, the ask closed" "0|1|" \
  "$RC|$(ls_waivers)|$(ls_answers)"
: > "$OP_DIR/count"; ls_diag; LS_RC="$RC"; LS_OUT="$OUT"
ls_add T34 lib/f1.sh "$(ls_rec 8)#1"
expect_eq "LS-14 after the waiver, a diagnosis and a fix of the newer reading are refused (exit 1 each) and put the ask no second time: no opinion asked, two rounds, none open" \
  "1|1|0|0|2|" "$LS_RC|$RC|$(op_count)|$(ls_born T34)|$(ls_cap_opens)|$(ls_answers)"
expect_regex "LS-14b …the diagnosis's refusal saying the question is waived and the run goes on" \
  'diagnose refused — adversarial is waived: .* Go on: bash [^ ]*/session-poker\.sh tick says what is next\.' "$LS_OUT"
expect_regex "LS-14c …and the fix's" 'task-add refused — adversarial is waived: .* Go on: bash [^ ]*/session-poker\.sh tick says what is next\.' "$OUT"
expect_absent "LS-14d …asking the person nothing" "the person is asked" "$OUT"
LS_H="$(git -C "$LS_WT" rev-parse HEAD)"
( printf 'F\n' >> "$LS_WT/a.sh" && git -C "$LS_WT" commit -qam "landing F" ) >/dev/null 2>&1
ls_read 9 "$LS_H" "$(git -C "$LS_WT" rev-parse HEAD)"
expect_eq "LS-15 a reading that fails after the waiver registers (exit 0) and opens the ask at the cap again with both answers" \
  "0|3|another pass;waive" "$RC|$(ls_cap_opens)|$(ls_answers)"
unbound

finish
