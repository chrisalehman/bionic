#!/bin/bash
# tests/release-approval-3.test.sh — release approval, part 3: the findings and checks it prints, the calls and counts among its facts, the
# forms its ask takes, and its print over a real run, 2.9.0's, frozen at the instant its release was asked (§EARLY, §CELL).

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/release-approval.prelude.sh"

wf_card() { fc_plan "$FC_GOOD"; fc_unpage; }

# rp_plant <state|lists> <record>… -> the path of a 2.8.0 fold's leftover beside PFC's log
rp_plant() {
  local c h
  c="$(_seal_copy "$PFC")" && [ -f "$c" ] || return 0
  h="off=$(wc -c < "$c" | tr -d ' ')"; [ "$1" = lists ] || h="$h|lines=$(awk 'END { print NR }' "$c")"
  if [ "$1" = state ]; then seal_leftover "$PFC" ".3124615347.$1" "state/v1|plugin=2.8.0|fold=3124615347|$h" "edge|$(tail -1 "$c")" "${@:2}"
  else seal_leftover "$PFC" ".3124615347.$1" "lists/v1|plugin=2.8.0|fold=3124615347|$h" "${@:2}"; fi
}
CN_EVS="$FC_GOOD
$(awk 'BEGIN { for (i = 0; i < 193; i++) {
  t = sprintf("2026-10-12T14:%02d:%02dZ", int(i / 60), i % 60)
  if (i < 164) printf "run/v1|ev=hand|what=amend|name=w-%d|by=fixture|why=widen the files|at=%s\n", i, t
  else printf "run/v1|ev=hand|what=bypass|act=landed T%d by hand|by=fixture|why=the line was down|at=%s\n", i, t }
  for (i = 1; i <= 3; i++) printf "run/v1|ev=hand|what=%s-unjudged|deadline=7|why=ran out of time|at=2026-10-12T15:00:0%dZ\n", (i == 1 ? "turn-end" : i == 2 ? "command" : "dispatch"), i }')"
CA_EVS="$FC_GOOD
run/v1|ev=ruling|id=f1|row=T7|recorded=1792000300|writer=-|cause=three rows fix lib/x.sh|belongs=lib/x.sh|answer=pass|by=fourth-fix|text=split the reader|adds=20|at=2026-10-12T10:40:00Z
run/v1|ev=raise|allowance=fix-cap|from=2|to=3|by=orchestrator|row=T7|why=the fourth fix is owed past the cap|adds=30|at=2026-10-12T10:41:00Z
run/v1|ev=born|row=T7|reason=review S2 on|at=2026-10-12T10:41:30Z
run/v1|ev=repeat|head=$FC_R|from=$FC_C|by=orchestrator|why=code landed past the full run|adds=45|at=2026-10-12T10:42:00Z
run/v1|ev=ruling|id=b5|row=T5|recorded=1792000400|writer=-|cause=the tick misreads a row|belongs=lib/x.sh|answer=pass|by=task-add|text=Read the row.|adds=25|at=2026-10-12T10:43:00Z
run/v1|ev=born|row=T5|reason=own|at=2026-10-12T10:43:30Z
run/v1|ev=born|row=T6|reason=review S4 off|judged=a leftover in code this run opened|by=orchestrator|at=2026-10-12T10:44:00Z
run/v1|ev=raise|allowance=overrun-tests|from=10000|to=12000|by=Pat|said=raise tests to 12000|adds=10|at=2026-10-12T10:45:00Z
run/v1|ev=repeat|head=$FC_R|from=$FC_C|by=person|why=run it once more|at=2026-10-12T10:46:00Z"
IN_W="the run keeps moving while the person is away, staging around each item only the person can settle,"
RU_EVS="$FC_GOOD
run/v1|ev=ruling|id=r1|recorded=1792000000|cause=c|answer=pass|at=2026-10-12T10:30:00Z
run/v1|ev=ruling|id=r1|shown=2|at=2026-10-12T10:31:00Z
run/v1|ev=ruling|id=r2|recorded=1792000100|cause=c|answer=object|kept=over-objection|fallback=f|at=2026-10-12T10:32:00Z
run/v1|ev=ruling|id=r3|recorded=1792000200|cause=c|at=2026-10-12T10:32:30Z
$(fc_line review "$FC_C" 2026-10-12T12:30:00Z 'record/wave-x/structure-whole.md|calls=r1:PASS,r2:FAIL' structure w-read pass whole)
run/v1|ev=instruct|act=given|id=I1|said=keep the run moving|at=2026-10-12T10:33:00Z
run/v1|ev=instruct|act=given|id=I2|said=stage around the person|at=2026-10-12T10:34:00Z
run/v1|ev=instruct|act=disposed|id=I2|to=carried|ref=continuation.md|at=2026-10-12T10:35:00Z
run/v1|ev=instruct|act=given|id=I3|said=$IN_W and so on|at=2026-10-12T10:35:30Z
run/v1|ev=raise|from=2|to=3|row=T9|by=orchestrator|at=2026-10-12T10:36:00Z"
ru_page() { fc_plan "$RU_EVS"; fc_page; }
sd_tick() { rm -f "$RFC/.bionic/tmp/tick-digest-$SID.state" "$RFC/.bionic/tmp/line-told-$SID.state"; sd_tick_on; }  # -> the tick's output, as a session's first
sd_tick_on() { POKE_BOUND=180 poke_pressure "$RFC" 8192 1.0 tick; printf '%s\n' "$OUT"; }  # -> the tick's output, past what the session was told
fc_crit() {  # <name> <question> <record>... -> a critic's roster row pushed the severity scale, its Files those records
  local n="$1" q="$2" f; shift 2; f="$(printf ',.bionic/docs/%s' "$@")"
  printf '%s|questions=%s\n' "$(roster_row_fixture session="$SID" name="$n" agent_id="a-$n" subagent_type=bionic:critic pushed=severity files="${f#,}")" "$q" >> "$(roster_of "$RFC")"
}
section "§SENTENCE: a carry holds its sentence: stated before the page, drawn on it, carried by its move, refused at the page when missing"
# fails-when: the page renders over a carry with no sentence or puts its approval first; or the Known limits refuse
# after the carry's move, or the carry waits on nothing the person can name; or a cause a decision asks is asked twice (SENT-5).
FC_SA=record/wave-x/structure.md#1; FC_SB=record/wave-x/structure-whole.md#1; FC_SC=record/wave-x/adversarial-whole.md#1
fc_record structure structure piece $'finding: 1 S3 on lib/x.sh:1 a name could be clearer\nsentence: 1 a name you read is unclear'
fc_record structure-whole structure whole $'finding: 1 S3 on lib/x.sh:1 a word could be plainer\nsentence: 1 a word you read is hard'
fc_aw $'finding: 1 S2 on lib/x.sh:1 a path could break\nshown: 1 cat lib/x.sh\nsentence: 1 a path you use could break'
fc_plan "$FC_GOOD
$(fc_deferred "$FC_SA" "$FC_SB")"
fc_said() { poke "$RFC" finding-move "$1" stated "The sentence of ${1##*/}."; printf '%s' "$RC"; }
fc_page
expect_eq "SENT-1 a carry with no sentence: the page refuses (exit 1), naming the finding and the verb that states it" "1|yes|yes" \
  "$FC_RC|$(fc_has "$FC_ERR" "REFUSED — $FC_SA is carried with no Known-limits sentence")|$(fc_has "$FC_ERR" "run: bash $BIONIC_HOOKS_DIR/session-poker.sh finding-move $FC_SA stated")"
expect_eq "SENT-1b …before the approval: no page is recorded and the release approval is not opened" "|" "$(fc_pages)|$(fc_owed | /usr/bin/grep -x approve:release)"
FC_SN="$(fc_said "$FC_SA")$(fc_said "$FC_SB")"
fc_page
expect_eq "SENT-2 each deferral states its sentence (exit 0), standing deferred still; the page renders (exit 0) and records its page, and asks no release while a third cause has no call" \
  "00|2|0|release-approval-$FC_H8.md|" "$FC_SN|$(bash "$FC_READER" "$PFC" findings | gc 'to=deferred')|$FC_RC|$(fc_pages)|$(fc_owed | /usr/bin/grep -x approve:release)"
expect_eq "SENT-2b …drawing each carried finding under Findings in its sentence, and no count line in place of them" "yes|yes|0" \
  "$(fc_has "$(fc_carried)" "The sentence of structure.md#1.")|$(fc_has "$(fc_carried)" "The sentence of structure-whole.md#1.")|$(fc_under Findings | gc 'carried as known limit')"
FC_SN="$(fc_said "$FC_SC")"; fc_page
FC_S4="$FC_SN|$(fc_sdec | gc 'a path you use could break (no call yet)')|$(fc_keys | gc finding:)|$(fc_decision 'is not asked: ' | gc -F "$FC_SC has no call yet: session-poker.sh finding-move $FC_SC fix|defer --why '<why>'")"
cp "$FC_LOG" "$TMPROOT/sent.log"; poke "$RFC" decisions put next 'whether it ships' --holds none "${PUT_PARTS[@]}" --grants "1=finding:$FC_SC:defer"; FC_SN="$RC"; fc_page
expect_eq "SENT-5 a cause an open decision asks opens no question of its own beside it: the page says it is asked, shows that decision, and asks no release until it is answered" "0|0|1|0|1|1|1|0|0" \
  "$FC_SN|$FC_RC|$(gc '|ev=ask|key=decide:' "$FC_LOG")|$(gc '|ev=ask|key=finding:' "$FC_LOG")|$(fc_sdec | gc 'a path you use could break (asked of you)')|$(fc_facts aside | gc 'whether it ships')|$(fc_decision 'is not asked: ' | gc "$FC_SC waits on the person's answer to D[0-9]")|$(fc_keys | gc approve:release)|$(fc_keys | gc finding:)"
cp "$TMPROOT/sent.log" "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
fr_call "$FC_SC" defer orchestrator 2026-10-12T15:00:00Z >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"; fc_page
expect_eq "SENT-4 a cause with no call is no decision of the person's: the page names its command and asks no release; once it is called to ship, the release is asked" \
  "0|1|0|1|approve:release approve:merge" "$FC_S4|$(fc_keys | fc_flat)"
fc_approved
fc_changelog
poke "$RFC" known-limits-part T3
expect_eq "SENT-6 with the carry's move and the release approved, the Known limits render (exit 0), the three sentences in the order their readings were registered" "0|- The sentence of structure.md#1.|- The sentence of adversarial-whole.md#1.|- The sentence of structure-whole.md#1." \
  "$RC|$(git -C "$RFC" show HEAD:CHANGELOG.md | /usr/bin/grep '^- The sentence' | paste -sd'|' -)"
FC_SK="$(fc_on_log finding_owed_key "$FC_SA")"; fc_on_log owed_open --answers "carry;fix" "$FC_SK" "a finding" "r" >/dev/null
poke "$RFC" finding-move "$FC_SA" defer --why 'carry it | the cache waits' --starter person
expect_eq "SENT-6b a move to defer with its why, which holds a bar, is written (exit 0), its bar as ¦" "0|1" "$RC|$(gc "|ref=$FC_SA|to=defer|.*|why=carry it ¦ the cache waits|" "$FC_LOG")"
FC_WAIT="$(fc_on_log ask_waits_on "$FC_SK" "$PFC" "$RFC")"; fc_inplace "$FC_LOG" sed 's/|event=release approval|/|event=release card|/'; seal_fixture "$PFC" "$FC_LOG"
expect_eq "SENT-6c the finding carried waits on the release approval, and an older log's own word for it is still read" "event release approval|event release card" \
  "$FC_WAIT|$(fc_on_log ask_waits_on "$FC_SK" "$PFC" "$RFC")"
fc_reset
fc_record structure structure piece; fc_record structure-whole structure whole; fc_aw
fc_unpage
# fails-when: the page falls back to the reviewer's title, or prints the title of a finding that states no sentence.
FC_SAID='A failed write is reported as saved, so your change is lost'
fc_aw $'finding: 1 S2 on lib/x.sh:1 x_write at lib/x.sh:1 skips the rc of mv\nshown: 1 cat lib/x.sh\nsentence: 1 '"$FC_SAID."
fc_plan "$FC_GOOD"; fc_page
FC_SDEC="$(fc_sdec)"
expect_eq "SENT-7 AC-15.3 the finding with no call prints the reviewer's sentence, with no file and line" "0|yes|0" \
  "$FC_RC|$(fc_has "$FC_SDEC" "$FC_SAID (no call yet)")|$(printf '%s\n' "$FC_SDEC" | gc -E '[a-z./-]+\.(sh|md):[0-9]+')"
expect_eq "SENT-7b AC-10.2 …a carried finding is printed in the sentence its call stated, none is counted as lacking one, and no line says one states none" \
  "0|yes|0" \
  "$(fc_facts finding-unstated | gc .)|$(fc_has "$(fc_under Findings)" "A message could be clearer. · record/wave-x/adversarial.md#1")|$(fc_out gc 'states no sentence')"
fc_aw

section "§STATED: a carried finding is drawn on the release approval in its stated sentence, word for word, and a sentence no page would show is refused when stated (AC-15.1)"
# fails-when: the page draws a carried finding as a count, or its sentence cut or reworded; a sentence stated for a finding
# the person moved to fix, which no page draws, is written, or an S1's is refused.
ST_SAID='A page cached before an edit is shown again, so you read words: the old ones.'
ST_ID=record/wave-x/structure.md#1
fc_record structure structure piece $'finding: 1 S3 on lib/x.sh:1 a cache keeps a page\nsentence: 1 a cached page is shown'
fc_aw $'finding: 1 S1 on lib/x.sh:1 a write is lost\nshown: 1 cat lib/x.sh\nsentence: 1 a write you make is lost'
fc_plan "$FC_GOOD
$(fc_deferred "$ST_ID")"
st_stated() { gc '|ev=finding|.*|stated=' "$FC_LOG"; }  # -> the sentences the run's log holds
poke "$RFC" finding-move "$ST_ID" stated "$ST_SAID"; ST_RC="$RC"
fc_page --preview
expect_eq "STATED-1 the carried finding's sentence is stated (exit 0) and written; the page (exit 0) draws it under Findings word for word, and no count of carried findings" \
  "0|2|0|1|0" "$ST_RC|$(st_stated)|$FC_RC|$(fc_carried | gc -F "S3 · $ST_SAID · ")|$(fc_under Findings | gc 'carried as known limit')"
poke "$RFC" finding-move "$FC_FID" fix --why 'fix it' --starter person; poke "$RFC" finding-move "$FC_FID" stated 'A fix no page shows.'; ST_RN="$RC"; ST_ON="$OUT"
poke "$RFC" finding-move record/wave-x/adversarial-whole.md#1 stated 'An S1 a release may carry.'; ST_R1="$RC"
expect_eq "STATED-2 a sentence for a finding the person moved to fix is refused (exit 1) naming the finding and why, and the log holds none of it; one for an open S1 is written (exit 0)" \
  "1|yes|yes|0|3" "$ST_RN|$(fc_has "$ST_ON" "REFUSED — $FC_FID ")|$(fc_has "$ST_ON" 'stands moved to fix')|$ST_R1|$(st_stated)"
fc_record structure structure piece; fc_aw; fc_unpage

section "§OWED-CHECKS: the page states each check owed before it, the whole-range release check and each declared name, as run with its result and head, or not run"
# fails-when: rr_facts drops the fact, so the page says nothing of a check that is owed; or a run behind the head counts.
oc_rows() {  # <page> -> the page with the integrate row declaring copies, and a test row T4
  fc_inplace "$1" awk '/^\| T3 \| 8 \|/ { sub(/merge into main/, "merge into main · before-card: copies"); print
    print "| T4 | 5 | test | the whole run | T1 | 30 | REQ-1 | — | — |"; next } { print }'
}
oc_run() { printf 'run/v1|ev=run|log=.bionic/tmp/runs/%s.log|head=%s|dirty=0|rc=%s|sha256=0|starter=orchestrator%s|at=2026-10-12T14:30:00Z\n' "$@"; }  # <name> <head> <rc> [|<field>=<value>]
cp "$RFC/.bionic/config.yaml" "$TMPROOT/oc-cfg" 2>/dev/null; printf 'release-check: bash tests/a.test.sh\n' >> "$RFC/.bionic/config.yaml"
printf 'head=%s rc=0\nbase=%s (base-sha)\n' "$FC_R" "$FC_B" > "$FC_REC/release-check-oc.log"
OC_L="release check over ${FC_B:0:8}..$FC_H8"
fc_plan "$FC_GOOD
$(oc_run main-copies "$FC_C" 0 "|card=copies")" "" oc_rows; fc_page --preview; OC_T="$(fc_tests)"
expect_eq "OC-1 no run at the head: the release check and the declared name each read not run, a run behind the head not counted" \
  "yes|yes|" "$(fc_has "$OC_T" "$OC_L · not run")|$(fc_has "$OC_T" "copies · not run")|$(fc_has "$OC_T" "copies · rc=")"
fc_plan "$FC_GOOD
$(fc_line check "$FC_R" 2026-10-12T14:20:00Z record/wave-x/release-check-oc.log)
$(oc_run main-copies-2 "$FC_R" 0 "|card=copies")" "" oc_rows; fc_page --preview; OC_T="$(fc_tests)"
expect_eq "OC-2 each run at the head: read as run with its result and head" "yes|yes" \
  "$(fc_has "$OC_T" "$OC_L · rc=0 at $FC_H8")|$(fc_has "$OC_T" "copies · rc=0 at $FC_H8")"
oc_shape() { bash -c '. "$1/roots.sh"; bionic_need plan-read.sh plan_shape_faults; plan_shape_faults "$2"; echo "rc=$?"' _ "$FC_LIB" "$PFC" 2>/dev/null | paste -sd'|' -; }
OC_S="$(oc_shape)"; sed -i.bak 's/^| T4 | 5 | test |/| T4 | 5 | tset |/' "$PFC"
expect_eq "OC-3 the write hook's shape check admits the mark, and reads a planted fault in the same row" "rc=1|yes" "$OC_S|$(fc_has "$(oc_shape)" 'kind tset is not one of')"
mv "$TMPROOT/oc-cfg" "$RFC/.bionic/config.yaml" 2>/dev/null || rm -f "$RFC/.bionic/config.yaml"
fc_unpage "$FC_REC/release-check-oc.log" "$PFC.bak"
fc_reset

section "§WAIVER-WORDS: a refuted criterion's waiver is the sentence stated for the finding that refutes it, the page is refused while there is none, and a limit the person carried is not put again (AC-16.1, AC-16.2)"
# fails-when: the waiver prints the test row's words, the criterion's name or not run; the page renders with no
# sentence; the person's carry writes no waiver, so the criterion is put again.
WW_ID=record/wave-x/evidence.md#1
WW_SAID="If you open two pages at once, the second shows the first page's words."
fc_record evidence evidence piece $'finding: 1 S2 on lib/x.sh:1 the cache key leaves out the page\nshown: 1 cat lib/x.sh\nrefutes: 1 AC-1.2'
fc_plan "$FC_GOOD
$(fc_spent evidence)
$(fc_line review "$FC_R" 2026-10-12T14:10:00Z record/wave-x/evidence.md evidence w-read fail piece)
$(fr_call "$WW_ID" fix orchestrator 2026-10-12T14:11:00Z)" "" fc_owed_now; fc_page
expect_eq "WW-1 no sentence stated: the page refuses (exit 1), naming the review and the command that states the sentence, and records no page" \
  "1|yes|yes|" "$FC_RC|$(fc_has "$FC_ERR" 'REFUSED — the evidence review fails')|$(fc_has "$FC_ERR" "run: bash $BIONIC_HOOKS_DIR/session-poker.sh finding-move $WW_ID stated")|$(fc_pages)"
poke "$RFC" finding-move "$WW_ID" stated "$WW_SAID"; WW_RC="$RC"; fc_page
WW_T="$(fc_table | /usr/bin/grep -F '|key=row:AC-1.2|')"; WW_D="$(fc_decision "$WW_SAID")"
expect_eq "WW-2 stated (exit 0), the page renders (exit 0): the waiver's decision reads the sentence, refuted by the auditor, carries the finding, and is the finding's one decision" \
  "0|0|yes|yes|yes|" "$WW_RC|$FC_RC|$(fc_has "${WW_D%%$'\n'*}" "$WW_SAID")|$(fc_has "$WW_T" '|why=refuted by the auditor')|$(fc_has "$WW_T" "|default=finding-move $WW_ID defer --why '<why>' --starter person|")|$(fc_has "$WW_T" 'not run on this release')$(fc_keys | /usr/bin/grep -xF "finding:$WW_ID")"
expect_eq "WW-3 …its heading names no criterion and no file" "0" "$(printf '%s\n' "${WW_D%%$'\n'*}" | gc -E 'AC-[0-9]|[a-z]+\.(sh|md)')"
poke "$RFC" finding-move "$WW_ID" defer --why 'the person carries it' --starter person; WW_RC="$RC"; fc_page
expect_eq "WW-4 the person's carry (exit 0) writes the criterion's waiver; the page (exit 0) lists the limit carried and waived, and puts neither again, by number or as an open ask" \
  "0|1|0|1|yes|11" "$WW_RC|$(gc '|ev=waiver|ac=AC-1.2|' "$FC_LOG")|$FC_RC|$(fc_carried | gc -F "S2 · $WW_SAID · ")|$(fc_has "$FC_OUT" '1 waived by you')|$(fc_keys | /usr/bin/grep -e 'row:AC-1.2' -e "finding:$WW_ID")$(fc_out /usr/bin/grep -v '^word: ' | gc -F 'AC-1.2')$(fc_facts waiver | gc '^AC-1.2 ')"
# A refutation registered with no cause has no sentence to state: the page asks for the criterion by its own words.
fc_record evidence evidence piece
fc_plan "$FC_GOOD
$(fc_line review "$FC_R" 2026-10-12T14:10:00Z record/wave-x/evidence.md evidence w-read flag piece)
run/v1|ev=proof|kind=verdict|ac=AC-1.2|verdict=REFUTED|head=$FC_R|evidence=record/wave-x/evidence.md|at=2026-10-12T14:10:00Z" "" fc_owed_now; fc_page
WW_T="$(fc_table | /usr/bin/grep -F '|key=row:AC-1.2|')"; WW_ID="$(sed -n "s/.*|default=finding-move \([^ |]*\) defer --why '<why>' --starter person|.*/\1/p" <<< "$WW_T")"
expect_eq "WW-5 a refutation no cause names: the page renders (exit 0), refused for no sentence, and its waiver is the person's call on the criterion" \
  "0||record/wave-x/evidence.md#AC-1.2" "$FC_RC|$(fc_has "$FC_ERR" REFUSED)|$WW_ID"
[ "$FC_RC" = 0 ] || printf '      the page said: %s\n' "$FC_ERR"
poke "$RFC" finding-move "${WW_ID:-none}" defer --why 'the person carries it' --starter person; WW_RC="$RC"; fc_page
expect_eq "WW-6 …which, typed, waives it (exit 0), and the page (exit 0) does not put it again" "0|0|yes|" \
  "$WW_RC|$FC_RC|$(fc_has "$FC_OUT" '1 waived by you')|$(fc_keys | /usr/bin/grep -e 'row:AC-1.2')"
fc_record evidence evidence piece; fc_unpage

section "§RUNS: the scorecard counts the narrow minutes from the room events"
# fails-when: the narrow minutes are counted only while a row is ready, or from a leftover state's room.
RR_EVS="$FC_GOOD
run/v1|ev=room|free=4|waiting=3|running=1|at=2026-10-12T11:00:00Z
run/v1|ev=room|free=0|waiting=3|running=5|at=2026-10-12T12:00:00Z"
rr_score() { fc_in "$POKER" landing-report --scorecard "$PFC" 2>/dev/null | /usr/bin/grep -E '^waste:'; }
fc_plan "$RR_EVS"
expect_contains "RUNS-2 AC-13.4 room for four, three rows waiting and one running for 60 minutes, then none free: narrow 60 min" \
  "narrow 60 min" "$(rr_score)"
RR_PS="$(rp_plant state 'sum|of=room|n=2|s=0|t=36000|last=1|on=1|w=')"
expect_eq "RUNS-4 ten hours of room in a leftover state change no narrow minute" "1|yes" \
  "$(gc '^sum|of=room|.*t=36000' "$RR_PS" 2>/dev/null)|$(fc_has "$(rr_score)" 'narrow 60 min')"

section "§OVERRUNS: the page lists each overrun line of the run's log with its budget, number and row"
# fails-when: the page reads overruns from the plan's text instead of the run's log, so one the log holds is absent,
# or lists an overrun with its budget, number or row missing.
OV_EVS="$FC_GOOD
run/v1|ev=overrun|budget=runs|n=7|amount=5|row=T4|at=2026-10-12T10:40:00Z
run/v1|ev=overrun|budget=tests|n=31|amount=30|row=-|at=2026-10-12T10:41:00Z"
fc_good; OV_NONE="$(fc_tests)"
fc_plan "$OV_EVS"; fc_page; OV_T="$(fc_tests)"
expect_eq "OV-0 precondition: the page renders (exit 0) and its Tests block holds a line" "0|yes" "$FC_RC|$(fc_has "$OV_T" 'whole suite: ')"
expect_eq "OV-1 a log with no overrun line: the page counts none" "" "$(fc_has "$OV_NONE" 'overrun')"
expect_eq "OV-2 AC-9.1 two overrun lines in the log: each is printed with its budget, its number, the declared amount and its row" \
  "yes|yes" "$(fc_has "$(fc_facts overrun)" 'runs · 7 · 5 · row T4')|$(fc_has "$(fc_facts overrun)" 'tests · 31 · 30 · no row')"

section "§COUNTS: each kind of hand act is one fact with its count and the list's path, never a line an act, and the three counts of hand acts are one"
# fails-when: one fact per act; the so-far line counts
# the late checks, so the three counts differ; or no list is written.
fc_plan "$CN_EVS"; rm -f "$FC_REC/hand-acts.md"; fc_page; CN_OUT="$FC_OUT"
CN_HAND="$(fc_facts handcount)"
expect_eq "CN-0 precondition: the page prints and names a kind of hand act" "0|yes" "$FC_RC|$(fc_has "$CN_HAND" 'amend · ')"
expect_eq "CN-1 AC-15.2 AC-9.2 164 amends and 29 bypasses: one entry per kind, each with its count and the list's path, and no hand line or hand-holds line on the page" \
  "2|yes|yes|0|0" \
  "$(printf '%s\n' "$CN_HAND" | gc .)|$(fc_has "$CN_HAND" 'amend · 164 · record/wave-x/hand-acts.md')|$(fc_has "$CN_HAND" 'bypass · 29 · record/wave-x/hand-acts.md')|$(printf '%s\n' "$CN_OUT" | gc 'by hand: ')|$(printf '%s\n' "$CN_OUT" | gc '^hand-holds:')"
expect_eq "CN-2 …and the so-far fact is printed and names no suite" "1|0" \
  "$(fc_facts sofar | gc 'run\.so-far: ')|$(fc_facts sofar | gc -e 'suites=' -e '\.test\.sh')"
CN_SF="$(printf '%s\n' "$CN_OUT" | sed -n 's/.*run\.so-far: \([0-9][0-9]*\) act.*/\1/p')"
CN_ACTS="$(fc_facts handholds | sed -n 's/.*hand-holds: .* · acts=\([0-9][0-9]*\) · .*/\1/p')"
CN_SUM="$(printf '%s\n' "$CN_HAND" | awk -F' · ' '$2 ~ /^[0-9]+$/ { s += $2; n++ } END { if (n) print s }')"
expect_eq "CN-3 AC-15.2 with three late ends beside them: the so-far count, the hand-holds acts= and the per-kind sum are one number" \
  "193|193|193" "$CN_SF|$CN_ACTS|$CN_SUM"
expect_eq "CN-4 the acting draw wrote hand-acts.md, one line per act with its kind, time, what it was done to and why" "193|yes|yes" \
  "$(gc '^- ' "$FC_REC/hand-acts.md" 2>/dev/null)|$(fc_has "$(cat "$FC_REC/hand-acts.md" 2>/dev/null)" '- bypass · 2026-10-12T14:02:44Z · landed T164 by hand · the line was down')|$(fc_has "$(cat "$FC_REC/hand-acts.md" 2>/dev/null)" '- amend · 2026-10-12T14:00:00Z · w-0 · widen the files')"
CN_P="$(rp_plant lists 'hand|what=intruder|act=planted|why=a stored item|at=2026-10-12T16:00:00Z')"; fc_page
expect_eq "CN-5 a hand act planted in a leftover of the lists beside the copy is in no page's print, where the log's acts are" "1|yes|" \
  "$(gc '^hand|what=intruder' "$CN_P" 2>/dev/null)|$(fc_has "$(fc_facts handcount)" 'amend · 164')|$(fc_has "$FC_OUT" 'intruder')"
rm -f "$FC_REC/hand-acts.md"

section "§OWN-ROWS: a row added by hand is a task the orchestrator added, on the page's calls and the sheet alike, and a review-born one is not"
# fails-when: a hand-added row is not counted, the page's so-far line lists the rows again, the sheet's line drops them,
# a review-born row counts, a row tied to a finding after its birth counts as own, or an own row with no cause is
# skipped.
ow_edit() {
  bash -c '. "$1/seal.sh" && _seal_place "$2" && mkdir -p "$_SEAL_HOME" && cp "$2" "${_SEAL_FILE%.seal}.approved"' _ "$FC_LIB" "$1" || return 1
  fc_inplace "$1" awk '/^\| T3 \|/ { print; for (i = 4; i <= 6; i++) printf "| T%d | 4 | build | row | — | 30 | REQ-1 | lib/x.sh | — |\n", i; next } { print }'
}
fc_plan "$FC_GOOD
run/v1|ev=born|row=T5|reason=own|at=2026-10-12T10:40:00Z
run/v1|ev=born|row=T6|reason=review S1 on|finding=$FC_FID|at=2026-10-12T10:41:00Z" "" ow_edit
fc_page; OW_CARD="$(fc_out sed -n 's/.*\(run\.so-far: .*\)/\1/p')"
OW_SHEET="$(fc_in "$POKER" sitrep "$PFC" 2>/dev/null | /usr/bin/grep '^run\.so-far: ')"
expect_eq "OW-0 precondition: the page renders and both print a so-far line" "0|yes|yes" "$FC_RC|$(fc_has "$OW_CARD" 'so-far: ')|$(fc_has "$OW_SHEET" 'so-far: ')"
expect_eq "OW-1 T4 hand-added, T5 born own, T6 born of a review: two tasks added are printed among the calls, T4 and T5, each at its row's size" "2|1|1" \
  "$(fc_calls born | gc .)|$(fc_calls born | gc -x 'T4, added to the plan after its approval — no reason recorded · adds 30 min')|$(fc_calls born | gc -x 'T5, born on its own call — no reason recorded · adds 30 min')"
expect_eq "OW-2 the sheet lists the two rows on its so-far line, and the page's so-far line does not" "yes|" \
  "$(fc_has "$OW_SHEET" " · 2 rows made on the orchestrator's own call: T4, T5")|$(fc_has "$OW_CARD" "own call")"
expect_eq "OW-3 T6 is counted on neither" "|0" "$(fc_has "$OW_SHEET" T6)|$(fc_calls born | gc '^T6')"
ow_edit8() {  # <page> -> ow_edit's page with T7 and T8 too, T8's section stating its cause
  ow_edit "$1" && fc_inplace "$1" awk '{ print } /^\| T6 \|/ { for (i = 7; i <= 8; i++) printf "| T%d | 4 | build | row | — | 30 | REQ-1 | lib/x.sh | — |\n", i }' \
    && printf '\n## T8 — row\n\ncause: the reader drops a row · belongs: lib/x.sh\n' >> "$1"
}
fc_plan "$FC_GOOD
run/v1|ev=born|row=T5|reason=own|at=2026-10-12T10:40:00Z
run/v1|ev=born|row=T6|reason=review S1 on|finding=record/wave-x/adversarial.md#2|at=2026-10-12T10:41:00Z
run/v1|ev=born|row=T7|reason=own|at=2026-10-12T10:42:00Z
run/v1|ev=finding|ref=$FC_FID|to=fixed|row=T7|by=orchestrator|at=2026-10-12T12:30:00Z
run/v1|ev=born|row=T8|reason=own|at=2026-10-12T10:44:00Z" "" ow_edit8
fc_page; OW_SHEET="$(fc_in "$POKER" sitrep "$PFC" 2>/dev/null)"
OW_BORN="$(fc_calls born | paste -sd'|' -)"
expect_eq "OW-4 precondition: the page renders, and the sheet counts eight tasks, three of them planned" "0|yes" \
  "$FC_RC|$(fc_has "$OW_SHEET" 'work.by-cause: 3 planned, 8 now; ')"
expect_eq "OW-5 AC-16.2 T7, born on its own call and then the fix a finding was moved to, counts under review on the sheet and is listed as own on neither" \
  "yes|yes|" \
  "$(fc_has "$OW_SHEET" "work.by-cause: 3 planned, 8 now; added: 2 for a review finding, 0 for a red whole run, 0 for a break a merge let through, 0 for a design change the person ruled, 3 on the orchestrator's own call — ")|$(fc_has "$OW_SHEET" " · 3 rows made on the orchestrator's own call: T4, T5, T8")|$(fc_has "$OW_BORN" T7)"
expect_eq "OW-6 AC-7.2 the release facts list each own task with its cause: T8's its section states, T4's and T5's that none is recorded" "1|1|1" \
  "$(fc_calls born | gc -x 'T8, born on its own call — because the reader drops a row · adds 30 min')|$(fc_calls born | gc -x 'T5, born on its own call — no reason recorded · adds 30 min')|$(fc_calls born | gc -x 'T4, added to the plan after its approval — no reason recorded · adds 30 min')"

section "§LATE-ENDS: the release approval counts the run's checks that ran late, a turn end's, a command's and a dispatch's, in one fact, and prints none when there are none"
# fails-when: a line per late check, none, or only the turn ends counted; a late command or dispatch counted as an act
# by hand; or a line when there were none.
LE_EV='run/v1|ev=hand|what=%s-unjudged|deadline=7|why=ran out of time|at=2026-10-12T10:%s:00Z'
LE_EVS="$FC_GOOD
run/v1|ev=hand|what=amend|why=widen the files|at=2026-10-12T10:30:00Z
$(printf "$LE_EV\n" turn-end 41 turn-end 42 turn-end 43 command 44 dispatch 45)"
fc_plan "$FC_GOOD"; fc_page --preview; LE_NONE="$FC_RC|$(fc_facts lateends | gc .)"
fc_plan "$LE_EVS"; fc_page
expect_eq "LE-0 precondition: the page prints and still counts the other hand act (amend 1)" "0|yes" "$FC_RC|$(fc_has "$(fc_facts handcount)" 'amend · 1 · record/wave-x/hand-acts.md')"
expect_eq "LE-1 five late checks in the log: one fact carries the count 5, and no hand entry names one" "5|0" \
  "$(fc_facts lateends)|$(fc_facts handcount | gc -e '-unjudged')"
expect_eq "LE-2 a run with no late end: the page prints (exit 0) and no late-end fact" "0|0" "$LE_NONE"

section "§CALLS: each of the orchestrator's calls is printed, one a line, with its sort, its reason and the minutes it adds"
# fails-when: a call is not printed, or is printed with no reason; a call has no minutes and no none recorded, or the
# person's raise is not printed as theirs.
ca_rulings() {  # <n> -> n design calls, each with its cause and what was decided
  awk -v n="$1" 'BEGIN { for (i = 1; i <= n; i++) printf "run/v1|ev=ruling|id=d%d|recorded=%d|writer=-|cause=cause %d|belongs=lib/x.sh|adds=15|answer=pass|by=rule|text=call %d|at=2026-10-12T10:%02d:00Z\n", i, 1792000000 + i, i, i, i }'
}
fc_plan "$FC_GOOD
$(ca_rulings 5)"; fc_page; CA_5N="$(fc_calls design | gc .)"
fc_plan "$FC_GOOD
$(ca_rulings 20)"; fc_page; CA_20N="$(fc_calls design | gc .)"
expect_eq "CA-0 AC-12.1 five and twenty design calls: each is printed, one a line" "0|5|20" "$FC_RC|$CA_5N|$CA_20N"
expect_eq "CA-2 each call is printed with what was decided and its reason" "1" \
  "$(fc_calls design | gc -x 'd7: call 7 — because cause 7 · opinion pass · review unanswered · adds 15 min')"

ca_sorts() { fc_facts call | awk -F' · ' '{ print $1 }' | LC_ALL=C sort | uniq -c | awk '{ printf "%s%s=%d", (NR > 1 ? " " : ""), $2, $1 }'; }  # -> each sort printed, by name, with its number of calls
fc_plan "$CA_EVS"; fc_page
expect_eq "CA-5 AC-19.1 AC-35.1 the print lists the three with their reasons and the minutes each adds" "1|1|1" \
  "$(fc_calls fourth-fix | gc -x 'T7: split the reader — because three rows fix lib/x.sh · opinion pass · adds 20 min')|$(fc_calls raise | gc -x 'T7: fix-cap 2 to 3 — because the fourth fix is owed past the cap · adds 30 min')|$(fc_calls repeat | gc -x "at ${FC_R:0:8}: a full run again, past ${FC_C:0:8} — because code landed past the full run · adds 45 min")"
expect_eq "CA-6 AC-35.1 a task born on its own call and one born of a finding on the orchestrator's judgment are listed with their reasons and minutes, the second naming no row of the plan; a review-born one is not" "1|1|0" \
  "$(fc_calls born | gc -x 'T5, born on its own call: Read the row. — because the tick misreads a row · adds 25 min')|$(fc_calls born | gc -x 'T6, born of a finding on the orchestrator'\''s judgment — because a leftover in code this run opened · adds not recorded')|$(fc_calls born | gc '^T7')"
expect_eq "CA-7 AC-35.1 the person's raise is printed as theirs with its minutes, and leaves the record; their repeat is no call" "1|0|1|0" \
  "$(fc_calls person-raise | gc -xF 'overrun-tests 10000 to 12000 — because Pat raised it: "raise tests to 12000" · adds 10 min')|$(fc_facts raise | gc 'overrun-tests 10000 to 12000')|$(fc_facts repeat | gc 'run it once more')|$(fc_calls repeat | gc 'run it once more')"
expect_eq "CA-7b AC-35.1 every call printed ends in its minutes, or says none is recorded" "6|6" \
  "$(fc_facts call | gc .)|$(fc_facts call | gc -E ' · adds ([0-9]+ min|not recorded)$')"
fc_good
expect_eq "CA-9 a run with no call: the page prints (exit 0) and no call" "0|0" "$FC_RC|$(fc_facts call | gc .)"
fc_plan "$FC_GOOD
run/v1|ev=ruling|id=dg1|row=|writer=-|question=adversarial|recorded=1792000500|cause=each writer drops its error|belongs=lib/x.sh|missed=each fix read one writer|adds=20|answer=pass|by=diagnosis|text=one error path|at=2026-10-12T10:47:00Z"
fc_page
expect_eq "CA-10 a diagnosis is printed in a sort of its own, with its question and what the last attempt missed, never as a design call" \
  "0|diagnosis=1|1|0" \
  "$FC_RC|$(ca_sorts)|$(fc_calls diagnosis | gc -x 'dg1, adversarial: one error path — because each writer drops its error; the last attempt missed it: each fix read one writer · opinion pass · review unanswered · adds 20 min')|$(fc_calls design | gc .)"

# Each cause is weighed once, whoever called it: three of one review, beside the one the covered world ships.
# fails-when: a cause called to fix is left out, or one whose fix has landed; a line drops who meets it, the reason or the
# cost, or does not say the person's call is theirs; the command beside it is one the tool refuses; a cause whose call no
# longer stands is listed as called, or the release is asked past it; a listed cause is counted a call of the scorecard's.
WG=record/wave-x/weighed.md
fr_causes "${FC_B:0:10}" "${FC_C:0:10}" adversarial flag piece "S2 on no lib/x.sh:1" "S1 on yes lib/x.sh:2" "S3 off no -" > "$FC_REC/weighed.md"
wg_call() { printf 'run/v1|ev=finding|ref=%s|to=%s|by=%s|why=%s|%s|at=2026-10-12T12:4%s:00Z\n' "$WG#$1" "$2" "$3" "$4" "$5" "$1"; }  # <n> <fix|defer> <by> <why> <its cost fields>
wg() { fc_facts weighed | /usr/bin/grep -F "$WG#$1 " || true; }  # <n> -> the lines of that cause
WG_EVS="$FC_GOOD
$(fr_proof "$FC_C" "$WG" adversarial flag piece 2026-10-12T12:30:00Z)
$(wg_call 1 defer orchestrator 'nobody saves twice' 'check=120|run=900|read=unread|shared=run:T9')
$(wg_call 2 fix Pat 'it loses \"work\"' 'check=60|run=none|read=300')
$(wg_call 3 defer orchestrator 'a cause since changed' 'of=S4 no|check=1')"
fc_plan "$WG_EVS"; fc_page --preview
WG_WHO='met by: a person saving twice loses the second save'
expect_eq "WG-1 a cause that ships: its rating, its sentence, who meets it, the call, the reason, the least a fix cost and the command that turns it round" \
  "$WG#1 · S2 · A save can be lost. · $WG_WHO · the run's call: ship it as a known limit — because nobody saves twice · the least a fix cost then: 1020 s (merge check 120 s, whole run 900 s, owed already by T9, read not read) · to turn it round: session-poker.sh finding-move $WG#1 fix --why '<why>' --starter person" \
  "$(wg 1)"
expect_eq "WG-2 a cause called to fix is listed too, and the person's call is said to be theirs" \
  "$WG#2 · S1 · A save can be lost. · $WG_WHO · your call: fix it first — because it loses \"work\" · the least a fix cost then: 360 s (merge check 60 s, whole run not taken yet, read 300 s) · to turn it round: session-poker.sh finding-move $WG#2 defer --why '<why>' --starter person" \
  "$(wg 2)"
expect_eq "WG-3 the cause whose call was held to what it no longer is has none: it is in no line of the calls, and the page says so beside it, asks no release and puts it to nobody" "3||1|1|0" \
  "$(fc_facts weighed | gc .)|$(wg 3)|$(fc_sdec | gc 'A save can be lost (no call yet)')|$(fc_decision 'is not asked: ' | gc -F "$WG#3 has no call yet: ")|$(fc_facts decision | gc -F ' · finding:')"
fc_seed_wg() { fc_published T6 "$FC_F6" > "$FC_SEED"; }
fc_seed_wg; fc_plan "$WG_EVS
$(fr_born T6 "$WG#2" 2026-10-12T12:45:00Z)
$(wg_call 3 defer orchestrator 'only a comment' 'check=1')" "" fc_t6_row; fc_page --preview; rm -f "$FC_SEED"
expect_eq "WG-4 its fix landed, a cause called to fix stays listed, with no call left to turn round; the third, called, is listed, and none of them is a call of the scorecard's" \
  "4|1|0|1|0|0" "$(fc_facts weighed | gc .)|$(wg 2 | gc 'your call: fix it first (fixed) — because ')|$(wg 2 | gc 'turn it round')|$(wg 3 | gc 'because only a comment')|$(fc_decision 'is not asked: ' | gc 'no call yet')|$(fc_facts call | gc .)"
fc_unpage "$FC_REC/weighed.md"

section "§RUN-COUNTS: release-note folds the run's counts at its instant from the calls the page draws, a waived criterion apart from the met"
# fails-when: the entry's calls are counted apart from the page's, a call or a waiver written after the instant is
# counted, a waived criterion is counted among the met, or a whole run is counted but once per log its proofs cite.
rn_counts() {  # <instant> -> the `run:` lines inside the fence release-note prints at the head and that instant
  fc_in "$POKER" release-note --at "$FC_R" --on "$1" "$PFC" 2>&1 | awk '/^```/ { f = !f; next } f && /^run: /'
}
fc_plan "$CA_EVS
run/v1|ev=waiver|ac=AC-1.2|by=Pat|said=I waive AC-1.2|at=2026-10-12T10:50:00Z
$(fc_line point "$FC_C" 2026-10-12T10:52:00Z record/wave-x/p.log)
$(fc_floor "$FC_R")
run/v1|ev=follow|head=$FC_R|result=green|log=record/wave-x/floor.log|at=2026-10-12T11:00:00Z"; fc_page
expect_eq "RC-0 precondition: the page prints six calls in five sorts" \
  "0|born=2 fourth-fix=1 person-raise=1 raise=1 repeat=1" "$FC_RC|$(ca_sorts)"
RC_ALL="$(rn_counts 2026-10-15T00:00:00Z)"
expect_eq "RC-1 AC-25.1 AC-27.1 past every fact: one line of counts, each sort the page's, the waived criterion apart from the met, the follower's one whole run the one full run, a proof of the point kind none" \
  "run: tasks=3 landed=2 planned=3 added=0 · full-runs=1 · criteria=2 met=1 waived=1 · calls=6 born=2 fourth-fix=1 person-raise=1 raise=1 repeat=1" \
  "$RC_ALL"
expect_eq "RC-2 at 10:41:30 only T1's landing and the raise are written by then: T2's landing, the later calls, the waiver and the full run are not counted" \
  "run: tasks=3 landed=1 planned=3 added=0 · full-runs=0 · criteria=2 met=1 waived=0 · calls=1 raise=1" \
  "$(rn_counts 2026-10-12T10:41:30Z)"
rc_card() { fc_out awk 'match($0, / [0-9]+ of [0-9]+ tasks landed/) { split(substr($0, RSTART + 1), a, " "); l = a[1]; t = a[3] }
  /acceptance/ && match($0, /[0-9]+ of [0-9]+ criteri(on|a) proved/) { split(substr($0, RSTART), a, " "); c = a[3]; w = 0
    if (match($0, /[0-9]+ waived by you/)) w = substr($0, RSTART, RLENGTH) + 0 }
  END { printf "landed=%s tasks=%s criteria=%s waived=%s", l, t, c, w }'; }
expect_eq "RC-3 AC-25.1 the page prints the tasks landed, the criteria and the waived the entry folds over the same run" \
  "landed=2 tasks=3 criteria=2 waived=1|landed=2 tasks=3 criteria=2 waived=1" \
  "$(rc_card)|$(printf '%s\n' "$RC_ALL" | awk '{ for (i = 1; i <= NF; i++) { split($i, k, "="); v[k[1]] = k[2] } } END { printf "landed=%s tasks=%s criteria=%s waived=%s", v["landed"], v["tasks"], v["criteria"], v["waived"] }')"
printf 'run/v1|ev=%s|at=2026-10-16T00:00:00Z\n' 'proof|ac=AC-1.1|evidence=record/generic-evidence.md' 'waiver|ac=AC-1.2|by=Pat|said=I waive AC-1.2' >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
expect_eq "RC-4 a proof and a waiver given again later count still" "$RC_ALL" "$(rn_counts 2026-10-15T00:00:00Z)"

section "§DROPPED-COUNT: the count of dropped tasks is the count the reader calls dropped (AC-3.1)"
# fails-when: the count keeps its own rule, so a task that landed and is named by a drop after it counts as dropped here.
dc_n() {  # <log lines> -> dropped tasks the facts count|those the reader calls dropped
  local n; fc_plan "$CA_EVS
$1"; n="$(rn_counts 2026-10-15T00:00:00Z | sed -n 's/^run: .* dropped=\([0-9]*\).*/\1/p')"
  printf '%s|%s' "${n:-0}" "$( . "$BIONIC_HOOKS_DIR/../payload/scripts/lib/units.sh"; units_rows "$PFC" | awk -F'\t' '$10 == "dropped" { n++ } END { print n + 0 }')"
}
dc_l() { printf 'run/v1|ev=%s|at=2026-10-13T0%s:00:00Z\n' "$1" "$2"; }
DC_3="$(dc_l 'drop|row=T3|why=x' 1)"; DC_1="$(dc_l 'drop|row=T1|why=x' 2)"
expect_eq "DC-1 AC-3.1 T3 pending, dropped, dropped and born again, and T1 landed then named by a drop: the facts count what the reader calls dropped" \
  "0|0 1|1 1|1 0|0 1|1" "$(dc_n '') $(dc_n "$DC_3") $(dc_n "$DC_3
$(dc_l 'born|row=T3|reason=again' 3)") $(dc_n "$DC_1") $(dc_n "$DC_3
$DC_1")"

section "§YOURS-APART: every print of the count of criteria states the person's own apart from the rest (AC-21.2)"
# fails-when: a criterion of the person's is added to the total, the met or the waived of the rest in any one print.
ya_two() { fc_inplace "$1" sed -e 's/^scale: wave$/scale: task/' -e '/| AC-1\.2 |/{p;s/2 | T1 \(.*\)| 9 |/3 | human \1| — |/p;s/AC-1\.3/AC-1.4/;}'; }
ya_all() { ya_two "$1" && fc_inplace "$1" sed '/^| — | AC/s/| T1 |/| human |/'; }
ya() {  # <edit> -> each line that counts criteria
  fc_plan "$FC_GOOD
run/v1|ev=proof|ac=AC-1.3|evidence=record/generic-evidence.md|auditor=CONFIRMED|at=2026-10-12T10:50:00Z
run/v1|ev=waiver|ac=AC-1.4|by=Pat|at=2026-10-12T10:51:00Z" "" "$1"; fc_page --preview
  { fc_out /usr/bin/grep -E '^(criteria|goal|acceptance): '; rn_counts 2026-10-15T00:00:00Z; fc_in "$POKER" pr-facts; } | sed -n 's/^run:.* · \(criteria.*\) · calls.*/\1/; /criteri/p'
}
expect_eq "YA-1 the facts, the theme, the note and the pull request" \
  "criteria: 2 criteria in the matrix · 0 waived by you
criteria: yours, counted apart: 2 criteria in the matrix · 1 waived by you
goal: overdue · ✖️ · the run · 1 of 2 criteria discharged; yours, counted apart: 1 of 2 criteria discharged, 1 waived · open: REQ-1
acceptance: ✖️ acceptance — 1 of 2 criteria proved; 1 owed by the close; yours, counted apart: 0 of 2 criteria proved; 1 waived by you, 1 awaiting your confirmation
criteria=2 met=1 waived=0 yours=2 yours-met=1 yours-waived=1
- 1 of 2 criteria met, 0 waived.
- The person's own criteria: 1 of 2 met, 1 waived." "$(ya ya_two)"
expect_eq "YA-2 a plan of the person's alone: each print counts theirs, none the rest" "3|0" \
  "$(ya ya_all | tee "$TMPROOT/ya" | gc -E '(apart|own criteria): [0-9] of 4')|$(gc -E '(— |· |^- )[0-9] of' "$TMPROOT/ya")"

section "§SENTENCE-OWED: the count of findings that need a sentence leaves out those that take none (AC-21.5)"
# fails-when: the count holds a finding the person called to fix, whose sentence finding-move stated refuses, or loses one it takes.
fc_record adversarial adversarial piece $'finding: 1 S1 on lib/x.sh:1 a write is lost\nshown: 1 cat lib/x.sh'
fc_aw $'finding: 1 S2 on lib/x.sh:1 a path could break\nshown: 1 cat lib/x.sh'
fc_plan "$(printf '%s\n' "$FC_GOOD" | /usr/bin/grep -v '|ev=finding|')
$(fr_call record/wave-x/adversarial.md#1 fix fixture 2026-10-12T12:01:00Z)"; fc_page --preview
expect_eq "SO-1 the one with no call is counted, the one the person called to fix is not and is still printed" "S2 · a path could break|S1 · a write is lost" \
  "$(fc_facts finding-unstated | sed 's/ (.*//')|$(fc_facts finding | sed 's/ (.*//')"
fc_record adversarial adversarial piece "$FC_S3"; fc_aw; fc_unpage

section "§AMENDMENTS: each amendment of the approved plan is printed among the calls, with the person's words and what it adopted"
# fails-when: an amendment is not printed, or printed without its words, what it adopted or its rows' minutes, or
# with the recorded answer, not the words typed; a run with no amendment reads otherwise.
AM_EVS="$FC_GOOD
run/v1|ev=cancel|of=approval|key=step3|by=Pat|said=take T5 and the tools room|via=amend|at=2026-10-12T10:50:00Z
run/v1|ev=approval|key=step3|by=Pat|said=approved|message=m-1|via=amend|first=2026-10-12T09:00:00Z|added=T5|changed=T1|allowances=overrun-tools|at=2026-10-12T10:50:00Z
run/v1|ev=ask|key=approve:amend|reply=approve plan|message=m-1|typed=take T5 and the tools room|at=2026-10-12T10:50:00Z
run/v1|ev=cancel|of=approval|key=step3|by=Pat|said=drop T6|via=amend|at=2026-10-12T10:55:00Z
run/v1|ev=approval|key=step3|by=Pat|said=drop T6|via=amend|first=2026-10-12T09:00:00Z|dropped=T6|at=2026-10-12T10:55:00Z
run/v1|ev=published|row=T5|commit=$FC_C|at=2026-10-12T10:56:00Z"
# Kept as approved, so the row it adds is the amendment's.
am_edit() {
  fc_inplace "$1" awk '{ print } /^\| T3 \|/ { print "| T5 | 4 | build | the y writer | — | 40 | REQ-1 | lib/y.sh | — |" }' || return 1
  bash -c '. "$1/seal.sh" && _seal_place "$2" && mkdir -p "$_SEAL_HOME" && cp "$2" "${_SEAL_FILE%.seal}.approved"' _ "$FC_LIB" "$1"
}
fc_plan "$AM_EVS" "" am_edit; fc_page
expect_eq "AM-1 two amendments: each is printed among the calls" "0|amend=2" "$FC_RC|$(ca_sorts)"
expect_eq "AM-2 each is printed with what it adopted and the person's words, and the minutes of the rows it added, the first as typed" "1|1" \
  "$(fc_calls amend | gc -xF 'added T5; changed T1; allowances added overrun-tools — because Pat approved it: "take T5 and the tools room" · adds 40 min')|$(fc_calls amend | gc -xF 'dropped T6 — because Pat approved it: "drop T6" · adds 0 min')"
# The approved text the later sections expect.
fc_page15 > "$TMPROOT/am-page" && bash -c '. "$1/seal.sh" && _seal_place "$2" && cp "$3" "${_SEAL_FILE%.seal}.approved"' _ "$FC_LIB" "$PFC" "$TMPROOT/am-page"
fc_good
expect_eq "AM-3 a run with no amendment: the page prints (exit 0) and no amendment" "0|0" "$FC_RC|$(fc_calls amend | gc .)"

section "§RULINGS: the print lists each design call with the opinion's answer and the review's, and one kept over an objection"
# fails-when: rr_facts lists only passed calls, counts a stamp, or reads the wrong review answer.
ru_page; RU_OUT="$(fc_out fc_flat)"
expect_eq "RU-0 precondition: the page prints (exit 0) and its whole-suite fact" "0|yes" "$FC_RC|$(fc_has "$RU_OUT" 'whole suite: ')"
expect_eq "RU-1 r1, r2 kept over the objection, and r3 with no answer: an entry each, written before calls carried minutes, so none is recorded, and three design calls counted" "1|1|1|3|1" \
  "$(fc_calls design | gc -x 'r1 — because c · opinion pass · review PASS · adds not recorded')|$(fc_calls design | gc -x 'r2 — because c · opinion object · kept over-objection · fallback f · review FAIL · adds not recorded')|$(fc_calls design | gc -x 'r3 — because c · opinion not asked · review unanswered · adds not recorded')|$(fc_calls design | gc .)|$(fc_calls raise | gc .)"

section "§INSTRUCTIONS: the print holds each standing instruction with no home, and none that has one"
# fails-when: rr_facts reads no instruction lines, or names a disposed one.
ru_page
expect_eq "IN-1 I1 and I3 given and not disposed, I2 disposed: two are printed, I1 with its words, and none is I2" "2|1|0" \
  "$(fc_facts instruction | gc .)|$(fc_facts instruction | gc '^I1 · keep the run moving$')|$(fc_facts instruction | gc '^I2')"
expect_eq "IN-2 the print keeps long words whole" "yes" "$(fc_has "$(fc_facts instruction)" "I3 · $IN_W and so on")"

section "§RAISES: an allowance the approved plan states is raised to the number the person gives on the command, and every reader of it reads the raise"
# fails-when: a raise is absent from the page; budget_rule or the code room read the text past a raise; a
# raise is written with no number, one not above the value, for an unstated allowance, or without the person's words
# or minutes.
ra_rule() { sed 's/^release: 1\.0\.0$/&\noverrun-tests: 10000/' "$1" > "$1.n" && mv "$1.n" "$1"; }
ra_said() { gc '|ev=raise|' "$FC_LOG" || :; }
ra_lib() { ( cd "$RFC" && bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/plan-read.sh" && shift && "$@"' _ "$FC_LIB" "$@" 2>&1 ); }
ru_page
expect_eq "RA-1 a raise line written before raises named their allowance reads as the fix cap's: listed with its row among the calls" \
  "1" "$(fc_calls raise | gc -x 'T9: fix-cap 2 to 3 — no reason recorded · adds not recorded')"
fc_plan "$FC_GOOD
run/v1|ev=approval|key=size-room|by=fixture|said=room for T9: 47,000 characters|n=47000|at=2026-10-12T10:20:00Z" "" ra_rule
fc_on_log owed_approved_keep "$PFC" || echo "RA: the approved text of $PFC was not kept"
RA_BEFORE="$(ra_lib budget_rule "$PFC" tests)|$(ra_lib plan_size_room "$PFC")"
expect_eq "RA-2 precondition: the approved plan states overrun-tests: 10000, and the person approved a room of 47,000" \
  "0 10000 approved|47000 fixture" "$RA_BEFORE"
ra_poke() { fc_ap raise overrun-tests "$@"; }
ra_budget() { fc_on_log owed_open --answers "raise $1 to <n>" "budget:$1" "budget: $1 of T3" "$2" >/dev/null; }
ra_open() { fc_owed | gc -x "$1" || :; }
ra_budget tests 'tests 9000/0 at the landing of T3, past its rule of 10000 over: nothing landed, and the person rules'
ra_budget code 'code 900/0 at the landing of T3, past its rule of 500 over: nothing landed, and the person rules'
ra_poke --adds 10
expect_eq "RA-3 a raise with no number: the usage error (exit 2), nothing appended, the ask open" "2|0|1" "$RC|$(ra_said)|$(ra_open budget:tests)"
ra_poke 12000 'raise tests to 12000' --adds 10
expect_eq "RA-3b a number or words passed to the verb: the usage error (exit 2), nothing appended" "2|0" "$RC|$(ra_said)"
fc_ap raise overrun-tools --to 20 --adds 10; RA_UNSTATED="$RC|$(ra_said)"
expect_eq "RA-4 an allowance the approved plan does not state: refused (exit 1), nothing appended" "1|0" "$RA_UNSTATED"
expect_contains "RA-4b …naming the allowance" 'states no overrun-tools to raise' "$OUT"
ra_poke --to 9000 --adds 10
expect_eq "RA-5 a number not above the allowance's value: refused (exit 1) naming it, no raise appended, the ask open" "1|0|yes|1" \
  "$RC|$(ra_said)|$(fc_has "$OUT" '9000 is not above the value of overrun-tests, 10000')|$(ra_open budget:tests)"
ra_poke
expect_eq "RA-5d AC-35.1 a raise naming no task and stating no minutes: the usage error (exit 2) naming them, nothing appended" "2|0|yes" \
  "$RC|$(ra_said)|$(fc_has "$OUT" "--adds <the minutes it adds>")"
fc_page --preview; RA_ASKED="$(fc_decisions | fc_flat)"
ra_poke --to 12000 --adds 10; RA_RC="$RC"
fc_ap raise size-room --to 50000 --adds 10; RA_RC="$RA_RC|$RC"
expect_eq "RA-6 the person's numbers raise each of the two kinds (exit 0 each)" "0|0" "$RA_RC"
expect_eq "RA-7 AC-10.1 budget_rule tests prints 12000 approved+raise and the code room 50000: each reader reads the raise" \
  "0 12000 raised|50000 $GIT_AUTHOR_NAME" "$(ra_lib budget_rule "$PFC" tests)|$(ra_lib plan_size_room "$PFC")"
expect_eq "RA-8 AC-9.2 the raise names the person beside the command they gave, and the allowance before and after" "1" \
  "$(gc "|ev=raise|allowance=overrun-tests|from=10000|to=12000|by=$GIT_AUTHOR_NAME|said=approve raise overrun-tests --to 12000|adds=10|use=toolu_typed[0-9]*|at=" "$FC_LOG")"
RA_N="$(ra_said)"; RA_W="$(ra_lib allowance_raise "$PFC" overrun-tests 12000 13000 10 "$GIT_AUTHOR_NAME" '' >/dev/null; echo $?)"
expect_eq "RA-9 AC-9.2 the one writer refuses a raise naming the person with no words (exit 2), nothing appended" "2|2|2" "$RA_N|$RA_W|$(ra_said)"
RA_W="$(ra_lib allowance_raise "$PFC" overrun-tests 12000 13000 '' orchestrator '' >/dev/null; echo $?)"
expect_eq "RA-9b AC-35.1 the one writer refuses a raise with no number of minutes (exit 2), nothing appended" "2|2" "$RA_W|$(ra_said)"
fc_page; RA_OUT="$(fc_out fc_flat)"
expect_eq "RA-10 AC-10.1 AC-35.1 the person's raise is theirs: it is printed among the calls with its allowance, its value before and after, the words and its minutes, and on no other line" "0|yes|1" \
  "$FC_RC|$(fc_has "$(fc_calls person-raise)" "overrun-tests 10000 to 12000 — because $GIT_AUTHOR_NAME raised it: \"approve raise overrun-tests --to 12000\" · adds 10 min")|$(fc_out gc '10000 to 12000')"
expect_eq "RA-11 AC-8.2 before the raise both budgets' asks are the person's decisions; after it, the tests budget's is closed and not listed, the code budget's still is" \
  "yes|yes|0|yes|1" \
  "$(fc_has "$RA_ASKED" 'Asked of you: tests 9000/0')|$(fc_has "$RA_ASKED" 'Asked of you: code 900/0')|$(fc_decisions | gc 'tests 9000/0')|$(fc_has "$(fc_decisions | fc_flat)" 'Asked of you: code 900/0')|$(ra_open budget:code)"
fc_on_log owed_open --answers "raise tests to 15000;raise tests to <n>" --proposes budget:tests "budget: tests of T3" "raise tests to 15000 lets T3 in" >/dev/null
ra_poke --to 15000 --adds 5
expect_eq "RA-12 a budget's ask that proposes a number: the raise to it (exit 0) is recorded and closes the ask" \
  "0|1|0" "$RC|$(gc "|ev=raise|allowance=overrun-tests|from=12000|to=15000|by=$GIT_AUTHOR_NAME|said=approve raise overrun-tests --to 15000|adds=5|use=toolu_typed[0-9]*|at=" "$FC_LOG")|$(ra_open budget:tests)"
rm -f "$(fc_on_log owed_approved "$PFC")"

section "§STANDING-USES: the print holds each standing approval and each use with its date, and none when the log holds none"
# fails-when: the standing approvals or their uses do not reach the page, or it draws one for a log with none.
SU_EVS="$FC_GOOD
run/v1|ev=approval|key=standing.1|by=$GIT_AUTHOR_NAME|scope=approval:deploy-web|covers=deploy-web:T3:1.1|said=deploys are yours|at=2026-10-12T10:30:00Z
run/v1|ev=approval|key=deploy-web|by=standing.1|said=deploys are yours|at=2026-10-13T10:31:00Z"
fc_good; SU_NONE="$FC_RC|$(fc_out gc 'standing approval')|$(fc_facts standing | gc .)"
fc_plan "$SU_EVS"; fc_page; SU_OUT="$(fc_out fc_flat)"
expect_eq "SU-0 precondition: the page renders (exit 0) and its Tests block holds a line" "0|yes" "$FC_RC|$(fc_has "$(fc_tests)" 'whole suite: ')"
expect_eq "SU-1 a standing approval and one use: two facts, the approval with its words, then the use with its date" "2|yes|yes" \
  "$(fc_facts standing | gc .)|$(fc_has "$(fc_facts standing)" 'standing: standing.1 approval:deploy-web — deploys are yours')|$(fc_has "$(fc_facts standing)" 'standing.1 covered deploy-web · 2026-10-13')"
expect_eq "SU-2 a log with no standing approval: the page prints and names none" "0|0|0" "$SU_NONE"

section "§RULING-CITED: the facts show each act let through on a standing permission, with the permission it names (REQ-12 AC-12.2)"
# fails-when: only the first use is kept, or a use is printed without its permission; one is lost once lifted; an act the screen answered is listed.
rc_use() { printf '\nrun/v1|ev=asked|key=act:publishes|act=publishes|object=npm publish|use=%s|by=lead%s|command=npm publish|at=2026-10-13T10:3%s:00Z' "$@"; }
fc_plan "$FC_GOOD
run/v1|ev=approval|key=standing.1|by=$GIT_AUTHOR_NAME|scope=act publishes on npm publish|covers=publishes|said=ship when green|at=2026-10-12T10:30:00Z$(rc_use a '|permit=standing.1|said=ship when green' 1; rc_use b '|permit=standing.1|said=ship when green' 2; rc_use c '' 3)
run/v1|ev=approval|key=standing.1|by=$GIT_AUTHOR_NAME|lifted=1|at=2026-10-13T10:40:00Z"; fc_page
expect_eq "RC-1 AC-12.2 two acts on one permission are two facts, each naming it and its words" "0|2|2" \
  "$FC_RC|$(fc_facts permitted | gc .)|$(fc_facts permitted | gc 'publishes on npm publish · standing.1, ship when green · 2026-10-13')"

section "§WORD: the facts name, for each record of the person's word, the call the lead typed, and mark each with no event from the gate"
# fails-when: a record is not listed, one whose call has no event of the gate's is said to be the lead's, a record of the
# orchestrator's or of a standing approval is listed, or a real typed call is not the one named.
fc_plan "$FC_GOOD
run/v1|ev=approval|key=step1|by=$GIT_AUTHOR_NAME|said=approved|at=2026-10-13T10:00:00Z
run/v1|ev=asked|act=session-poker.sh waive|object=x|use=toolu_a|by=lead|at=2026-10-13T10:01:00Z
run/v1|ev=waiver|ac=AC-1.2|by=$GIT_AUTHOR_NAME|why=w|use=toolu_a|at=2026-10-13T10:01:01Z
run/v1|ev=finding|ref=r.md#1|to=defer|by=$GIT_AUTHOR_NAME|why=w|use=toolu_b|at=2026-10-13T10:02:00Z
run/v1|ev=finding|ref=r.md#2|to=T1|by=orchestrator|at=2026-10-13T10:02:01Z
run/v1|ev=approval|key=web|by=standing.1|said=w|at=2026-10-13T10:03:00Z"
fc_page --preview; expect_eq "WD-1 AC-31.3 each record by its call, and those with no event marked, the orchestrator's and a standing approval's left out" "0|1|1|0" \
  "$FC_RC|$(fc_facts word | gc 'typed by the lead · waiver AC-1.2 in toolu_a$')|$(fc_facts word | gc 'no event from the gate · .*approval step1, finding r.md#1$')|$(fc_facts word | gc 'r.md#2\|web')"
( cd "$RFC" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$POKER" waive AC-1.1 --why 'no host' ) >/dev/null 2>&1
fc_page --preview; expect_eq "WD-2 …a waiver typed through the gate is named with its call" "1" "$(fc_facts word | /usr/bin/grep -cE 'waiver AC-1.1 in toolu_typed[0-9]+$')"

section "§STANDING-RED: a standing red is named by the tick, the sitrep and the page, each with its suite and head, until its suite next runs green"
# fails-when: one of the three omits an open standing red, the page's fact is not emitted, or one still names it after
# a later green verdict of its suite.
SD_WORDS="its failing lines fail at the accepted head too"
SD_LINE="standing red a.test.sh at ${FC_C:0:8}: $SD_WORDS"
SD_STAND="run/v1|ev=standing|head=$FC_C|suite=a.test.sh|lines=1|log=/fixture/standing-a.log|cause=code|against=-|at=2026-10-12T14:00:00Z"
SD_PUB="run/v1|ev=published|row=T6|commit=$FC_F6|kind=queue|by=w-T6|why=landed|at=2026-10-12T14:10:00Z"
sd_card() { fc_page --preview; fc_tests; }  # -> the page's Tests block
sd_sitrep() { fc_in "$POKER" sitrep "$PFC" 2>/dev/null; }
sd_names() {  # <text> -> yes when the text holds the line
  case "$(printf '%s\n' "$1" | fc_flat)" in *"$SD_LINE"*) echo yes ;; esac
}
fc_plan "$FC_GOOD
$SD_STAND
$SD_PUB" "" fc_t6_row
SD_CARD="$(sd_card)"; SD_SR="$(sd_sitrep)"; SD_TICK="$(sd_tick)"
expect_eq "sd0 precondition: the page renders its Tests block, the sitrep prints its suites line and the tick prints its sitrep line (the extractors read real output)" "yes|yes|yes" \
  "$(fc_has "$SD_CARD" 'whole suite: ')|$(fc_has "$SD_SR" 'tests.suites-run: ')|$(fc_has "$SD_TICK" 'poker: sitrep ')"
expect_eq "sd1 the tick, the sitrep and the page each print standing red a.test.sh at ${FC_C:0:8}" "yes|yes|yes" "$(sd_names "$SD_TICK")|$(sd_names "$SD_SR")|$(sd_names "$SD_CARD")"
SD_MUT="$TMPROOT/sd-mut"
fc_copy "$SD_MUT"
sed '/standing-red/d' "$BIONIC_HOOKS_DIR/poker/plan.sh" > "$SD_MUT/hooks/poker/plan.sh"
expect_eq "sd1m-pre the plant changed the copy's plan.sh (it emits the fact today)" "1" \
  "$(cmp -s "$BIONIC_HOOKS_DIR/poker/plan.sh" "$SD_MUT/hooks/poker/plan.sh" && echo 0 || echo 1)"
SD_MCARD="$( ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$SD_MUT/hooks/session-poker.sh" release-approval --preview "$PFC" 2>/dev/null ) | fc_flat)"
expect_eq "sd1m the page with its standing-red fact not emitted still prints its regression and names nothing of the standing red" "yes|" "$(fc_has "$SD_MCARD" 'whole suite: ')|$(sd_names "$SD_MCARD")"
SD_GREEN="run/v1|ev=verdict|row=T6|commit=$FC_F6|suite=a.test.sh|result=green|log=/fixture/T6-green.log|at=2026-10-12T14:20:00Z"
fc_plan "$FC_GOOD
$SD_STAND
$SD_PUB
$SD_GREEN" "" fc_t6_row
SD_CARD2="$(sd_card)"; SD_SR2="$(sd_sitrep)"; SD_TICK2="$(sd_tick)"
expect_eq "sd2-pre the same three surfaces still print (their extractors read real output)" "yes|yes|yes" \
  "$(fc_has "$SD_CARD2" 'whole suite: ')|$(fc_has "$SD_SR2" 'tests.suites-run: ')|$(fc_has "$SD_TICK2" 'poker: sitrep ')"
expect_eq "sd2 after a later green verdict of a.test.sh none of the three names it" "||" "$(sd_names "$SD_TICK2")|$(sd_names "$SD_SR2")|$(sd_names "$SD_CARD2")"
printf 'run/v1|ev=published|row=T7|commit=%s|kind=queue|by=w-T7|why=landed|at=2026-10-12T14:30:00Z\n' "$FC_F6" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
SD_P="$(rp_plant state "pub|row=T8|first=2026-10-12T14:30:00Z|n=1|ev=published|row=T8|commit=$FC_F6|kind=queue|by=w-T8|why=landed|at=2026-10-12T14:30:00Z")"; SD_TICK3="$(sd_tick_on)"
expect_eq "sd3 a landing in a leftover state beside the copy is owed by no tick, where the log's new landing is" "1|yes|" \
  "$(gc '^pub|row=T8|' "$SD_P" 2>/dev/null)|$(fc_has "$SD_TICK3" "LANDED T7 $FC_F6")|$(fc_has "$SD_TICK3" 'LANDED T8')"

section "§STANDING-FINDINGS: a question's newest pass is its whole reading: a defect two passes registered is listed once on the page, in the Known limits and in the PR facts"
# Pass 2 restates one of pass 1's two deferrals and drops the other.
# fails-when: a defect both passes registered prints twice on the page, the rendered Known limits or the PR facts, or the defect
# the second pass dropped prints at all.
ra_c() {  # <n> <S> <reach> <title> <sentence> -> the lines of one cause at lib/x.sh:1
  fr_cause "$1" "$2" "$3" yes "$4" lib/x.sh:1; printf 'shown: %s cat lib/x.sh\nsentence: %s %s\n' "$1" "$1" "$5"
}
sf_rec() {  # <name> <the causes' lines> <count> -> a rated adversarial pass over B..C in the readers' grammar
  printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: piece\ncauses: %s\n%s\n\nwhat the reader found\n' \
    "${FC_B:0:10}" "${FC_C:0:10}" "$3" "$2" > "$FC_REC/$1.md"
}
SF_A=record/wave-x/critic-adversarial.md; SF_B=record/wave-x/critic-adversarial-2.md
sf_rec critic-adversarial "$(ra_c 1 S3 on 'the cache keeps an old page' 'A stale cache can serve you an old page.'
  ra_c 2 S3 on 'the log is never rotated' 'A busy log is never rotated and fills the disk.')" 2
sf_rec critic-adversarial-2 "$(ra_c 1 S3 on 'the cache serves a page from before an edit' 'After an edit the cache may still show the page as it was.')
restates: 1 record/wave-x/critic-adversarial.md#9" 1
fc_plan "$FC_GOOD"
new_roster "$RFC"
fc_crit sf-crit adversarial "$SF_A" "$SF_B"
poke "$RFC" proof-add review "$SF_A" --question adversarial --reader sf-crit; SF_R1="$RC"; SF_O1="$OUT"
poke "$RFC" proof-add review "$SF_B" --question adversarial --reader sf-crit; SF_R2="$RC"; SF_O2="$OUT"
SF_ST=""; for SF_ID in "$SF_A#1" "$SF_A#2" "$SF_B#1"; do
  SF_S="$(sed -n "s/^sentence: ${SF_ID##*#} //p" "$RFC/.bionic/docs/${SF_ID%#*}")"; fr_call "$SF_ID" defer orchestrator 2026-10-12T14:45:00Z >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
  poke "$RFC" finding-move "$SF_ID" stated "$SF_S"; SF_ST="$SF_ST$RC"
done
# Acknowledged, so the draw is no longer held.
printf 'sweeper-ledger/v1|event=ack|name=sf-crit|at=2026-10-12T15:00:00Z\n' >> "$(ack_ledger_of "$RFC")"
expect_eq "(sf0) precondition: both passes register (exit 0) and write no outcome of a finding, and each finding called to ship states its sentence (exit 0 each)" "0|0|0|000" \
  "$SF_R1|$SF_R2|$(gc '^run/v1|ev=finding|ref=record/wave-x/critic-adversarial[-2]*\.md#[12]|.*to=deferred' "$FC_LOG")|$SF_ST"
expect_eq "(sf0b) the second pass registers with its link to no finding reported, and the finding stands on its own" "1" "$(printf '%s\n' "$SF_O2" | gc -F "$SF_B#1 restates $SF_A#9, which names no finding")"
[ "$SF_R1$SF_R2" = 00 ] || printf '%s\n%s\n' "$SF_O1" "$SF_O2" | sed 's/^/    | /' | head -12
sf_count() {  # <poker> -> `<card>|<known-limits-part>|<pr-facts>`: the lines naming the cache defect, then the rotated-log defect, on each
  local p="${1:-$POKER}" card kl pr
  card="$(fc_in "$p" release-approval "$PFC" 2>/dev/null | /usr/bin/grep -E '^finding(-[a-z]+)?: ')"
  fc_changelog
  fc_in "$p" known-limits-part T3 >/dev/null 2>&1
  kl="$(git -C "$RFC" show HEAD:CHANGELOG.md | awk '/^### Known limits/ { f = 1; next } /^#/ { f = 0 } f && /^- /')"
  fc_reset
  pr="$( fc_in "$p" pr-facts 2>/dev/null | awk '/^## Known limits/ { f = 1; next } /^## / { f = 0 } f && /^- /')"
  printf '%s|%s|%s~%s|%s|%s' "$(printf '%s\n' "$card" | gc -i 'cache')" "$(printf '%s\n' "$kl" | gc -i 'cache')" \
    "$(printf '%s\n' "$pr" | gc -i 'cache')" "$(printf '%s\n' "$card" | gc -i 'rotated')" \
    "$(printf '%s\n' "$kl" | gc -i 'rotated')" "$(printf '%s\n' "$pr" | gc -i 'rotated')"
}
SF_N="$(sf_count)"
expect_eq "(sf1) one line per defect on the page, in known-limits-part and in the PR facts" "1|1|1~0|0|0" "$SF_N"
SF_M="$TMPROOT/sf-mut"; SF_P=payload/scripts/lib/reader.sh
# lib/release-early.sh reaches session-poker.sh by payload/hooks.
fc_copy "$SF_M" && ln -s ../hooks "$SF_M/payload/hooks"
anchor file payload/scripts/lib/reader.sh '"|scope=" vf("scope")' '"|scope=" vf("evidence")' "$SF_M/$SF_P"
expect_eq "(sf1-m) the plant keys passes by record path, and under it the page, the Known limits and the PR facts each list the cache defect twice and the dropped one once" \
  "1|2|2|2~1|1|1" "$(cmp -s "$BIONIC_HOOKS_DIR/../$SF_P" "$SF_M/$SF_P" && echo 0 || echo 1)|$(sf_count "$SF_M/hooks/session-poker.sh")"
fc_reset; fc_unpage "$FC_REC"/critic-adversarial*.md "$(roster_of "$RFC")"

section "§PLAIN: a decision says in a sentence what is decided, and for each answer what follows"
# fails-when: a decision drawn as an id and a status word alone, without its row's words, its sentence or its own text;
# an answer names no consequence.
# pl_plain <decision> -> `<heading words>|<answers>|<answers of four words or more>`
pl_plain() {
  local a; a="$(fc_answers "$1")"
  printf '%s|%s|%s' "$(printf '%s\n' "$1" | awk -F' · ' '{ print $1 }' | wc -w | tr -d ' ')" \
    "$(printf '%s\n' "$a" | gc .)" "$(printf '%s\n' "$a" | awk -F': ' 'NF > 1 { $1 = ""; if (split($0, w, " ") >= 4) n++ } END { print n + 0 }')"
}
PL_SAID='A failed write is reported as saved, so your change is lost'
fc_aw $'finding: 1 S2 on lib/x.sh:1 x_write skips the rc of mv\nshown: 1 cat lib/x.sh\nsentence: 1 '"$PL_SAID."
fc_plan "$FC_GOOD
$(fr_call record/wave-x/adversarial-whole.md#1 defer orchestrator 2026-10-12T12:02:00Z "" "$PL_SAID.")" "" fc_owed_now
fc_ask budget:tests 'tests 9000/0 at the landing of T1, past its rule of 4000 over: nothing landed, and the person rules'
fc_page --preview --against finding:record/wave-x/adversarial-whole.md#1
PL_ROW="$(fc_decision 'AC-1.2')"; PL_FIND="$(fc_decision "$PL_SAID")"; PL_ASK="$(fc_decision 'tests 9000/0 at the landing of T1')"
expect_eq "PLAIN-0 precondition: the page draws (exit 0), and the extractor finds the criterion's, the finding's and the ask's decision" "0|yes|yes|yes" \
  "$FC_RC|$([ -n "$PL_ROW" ] && echo yes)|$([ -n "$PL_FIND" ] && echo yes)|$([ -n "$PL_ASK" ] && echo yes)"
expect_eq "PLAIN-1 AC-8.1 the criterion's decision is said in its Test design row's words, what its test fails when, and each of its two answers says what follows" \
  "yes|yes|yes|2|2" "$(fc_has "$(printf '%s' "$PL_ROW" | fc_flat)" 'Its test fails when: a second planted defect.')|$(fc_answers "$PL_ROW" | /usr/bin/grep -q '^waive (recommended, default): AC-1.2 is waived on your word' && echo yes)|$(fc_answers "$PL_ROW" | /usr/bin/grep -q '^run it: AC-1.2 stays open' && echo yes)|$(pl_plain "$PL_ROW" | cut -d'|' -f2-)"
expect_eq "PLAIN-2 AC-8.1 the decision that takes back a cause called to ship is its stated sentence, and each of its two answers says what follows" \
  "yes|yes|yes|2|2" "$(fc_has "$(printf '%s' "$PL_FIND" | fc_flat)" "$PL_SAID")|$(fc_answers "$PL_FIND" | /usr/bin/grep -q '^carry (default): it stays carried as a known limit' && echo yes)|$(fc_answers "$PL_FIND" | /usr/bin/grep -q '^fix now, one row (recommended): a row is added to fix it' && echo yes)|$(pl_plain "$PL_FIND" | cut -d'|' -f2-)"
expect_eq "PLAIN-3 AC-8.1 the ask is drawn in its own text, asked of you, and each of its two answers says what follows" \
  "yes|yes|yes|2|2" "$(printf '%s\n' "$PL_ASK" | head -1 | /usr/bin/grep -q '^Asked of you: tests 9000/0 at the landing of T1' && echo yes)|$(fc_answers "$PL_ASK" | /usr/bin/grep -qF 'raise: approve raise overrun-tests --to <n> --adds <minutes> raises it, and this ask closes' && echo yes)|$(fc_answers "$PL_ASK" | /usr/bin/grep -q '^keep: the rule stands, and the row past it lands only once its change fits under it' && echo yes)|$(pl_plain "$PL_ASK" | cut -d'|' -f2-)"
expect_eq "PLAIN-4 AC-8.1 no decision is an id and a status word alone: each heading holds more than six words" "yes|yes|yes" \
  "$([ "$(pl_plain "$PL_ROW" | cut -d'|' -f1)" -gt 6 ] && echo yes)|$([ "$(pl_plain "$PL_FIND" | cut -d'|' -f1)" -gt 6 ] && echo yes)|$([ "$(pl_plain "$PL_ASK" | cut -d'|' -f1)" -gt 6 ] && echo yes)"
fc_aw

section "§STRUCTURE-FINDING: a structure finding carried is counted among the printed findings, in its sentence"
# The structure finding is called to ship, so carried.
# fails-when: a structure reading's findings are left out of the page's count, or carried with no sentence.
SR_REL=record/wave-x/critic-structure.md
SR_SAID='Two copies of the page size can drift apart.'
printf '%s\n' "reviewed: ${FC_B:0:10}..${FC_C:0:10}" "question: structure" "result: flag" "scope: piece" \
  "check: reuse FLAG lib/x.sh:1 sizes the page again, as lib/y.sh does" "check: one-site PASS one owner each" \
  "check: first-principles PASS no cause worked around" "causes: 1" \
  "$(ra_c 1 S3 on 'the page size is computed in two places' "$SR_SAID")" > "$RFC/.bionic/docs/$SR_REL"
fc_plan "$FC_GOOD"
sr_count() { fc_facts findings; }  # the printed count of findings
sr_carried() { fc_carried | gc .; }  # the carried findings the page draws
fc_good; SR_N0="$(sr_count)"; SR_C0="$(sr_carried)"
new_roster "$RFC"
fc_crit sr-crit structure "$SR_REL"
poke "$RFC" proof-add review "$SR_REL" --question structure --reader sr-crit; SR_RC="$RC"
printf 'sweeper-ledger/v1|event=ack|name=sr-crit|at=2026-10-12T15:00:00Z\n' >> "$(ack_ledger_of "$RFC")"
fr_call "$SR_REL#1" defer orchestrator 2026-10-12T14:45:00Z "S3 on yes lib/x.sh" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
poke "$RFC" finding-move "$SR_REL#1" stated "$SR_SAID"; SR_RC="$SR_RC|$RC"
expect_eq "(sr0) precondition: the structure reading registers, and its finding called to ship states its sentence (exit 0 each)" "0|0" "$SR_RC"
[ "$SR_RC" = "0|0" ] || fc_show
# Drawn once the reader is acknowledged.
fc_page; SR_C1="$((SR_C0 + 1))"
expect_eq "(sr1) the page's count of findings rises by one with the structure reading, and its carried findings with it" \
  "$(( ${SR_N0:-0} + 1 ))|$SR_C1" "$(sr_count)|$(sr_carried)"
expect_eq "(sr2) …the page draws the structure finding in its sentence, which the reviewer's record holds" "1|1" \
  "$(fc_carried | gc -F "S3 · $SR_SAID · ")|$(gc -xF "sentence: 1 $SR_SAID" "$RFC/.bionic/docs/$SR_REL")"
# Rated S2 by a later pass it is a changed cause: the call held to the S3 it was no longer stands, and it waits.
SR_REL2=record/wave-x/critic-structure-2.md
sed -e 's/^cause: 1 S3 /cause: 1 S2 /' "$RFC/.bionic/docs/$SR_REL" > "$RFC/.bionic/docs/$SR_REL2"
fc_crit sr-crit2 structure "$SR_REL2"
poke "$RFC" proof-add review "$SR_REL2" --question structure --reader sr-crit2; SR_RC2="$RC"
[ "$SR_RC2" = 0 ] || fc_show
fc_page --preview
SR_DEC="$(fc_sdec)"
expect_eq "(sr3) a structure finding rated S2 registers open (exit 0), and the page draws it as a line that has no call yet" \
  "0|0|1" "$SR_RC2|$(gc "^run/v1|ev=finding|ref=$SR_REL2#1|.*to=deferred" "$FC_LOG")|$(printf '%s\n' "$SR_DEC" | /usr/bin/grep -F "${SR_SAID%.}" | gc 'S2 .*(no call yet)')"
rm -f "$RFC/.bionic/docs/$SR_REL" "$RFC/.bionic/docs/$SR_REL2" "$FC_REC"/release-approval-*.md "$(roster_of "$RFC")"

section "§FINDING-STANDS: a finding stands from the pass that raised it until it is settled, whatever pass of its question comes after"
# fails-when: a replaced pass's open finding leaves the list or the page when a later pass registers, or a restated
# finding loses its earlier id's sentence, or keeps a fix the restating pass read.
fst_rec() {  # <name> <question> <result> <count line> [<line>...] -> a pass over B..C in the readers' grammar
  local n="$1" q="$2" r="$3" c="$4"; shift 4
  { printf 'reviewed: %s..%s\nquestion: %s\nresult: %s\nscope: piece\n%s\n' "${FC_B:0:10}" "${FC_C:0:10}" "$q" "$r" "$c"
    [ $# -eq 0 ] || printf '%s\n' "$@"; printf '\nwhat the reader found\n'; } > "$FC_REC/$n.md"
}
fst_stand() { fc_lib 'proof_findings_standing "$2" "$3"'; }
fst_said() { fc_lib 's="$(proof_finding_stated "$2" "$4")"; printf "%s rc=%s" "$s" "$?"' "$1"; }
FST_A=record/wave-x/critic-structure.md; FST_B=record/wave-x/critic-structure-2.md
FST_SAID='A probe finding that no task, waiver or deferral answers.'
FST_CK=('check: one-site PASS one owner each' 'check: first-principles PASS no cause worked around')
fst_rec critic-structure structure flag 'causes: 1' 'check: reuse FLAG lib/x.sh:1 sizes the page again' "${FST_CK[@]}" \
  "$(ra_c 1 S2 on 'a probe finding left open' "$FST_SAID")"
fst_rec critic-structure-2 structure pass 'causes: 0' 'check: reuse PASS no new site' "${FST_CK[@]}"
fc_plan "$FC_GOOD"
new_roster "$RFC"
fc_crit fst-crit structure "$FST_A" "$FST_B"
poke "$RFC" proof-add review "$FST_A" --question structure --reader fst-crit; FST_R1="$RC"; FST_O1="$(fc_owed | gc -x 'waive:structure')"
poke "$RFC" proof-add review "$FST_B" --question structure --reader fst-crit; FST_R2="$RC"
expect_eq "(fst0) precondition: the pass with a cause registers and opens the structure waive ask, and the clean pass registers (exit 0 each)" "0|1|0" \
  "$FST_R1|$FST_O1|$FST_R2"
[ "$FST_R1$FST_R2" = 00 ] || fc_show
expect_eq "(fst1) the open finding of the replaced pass still stands, with no call" "$FST_A#1 S2 on unweighed" \
  "$(fst_stand | /usr/bin/grep -F 'critic-structure' | awk '{ print $1, $2, $3, $4 }')"
fc_page --preview
FST_DEC="$(fc_sdec)"
expect_eq "(fst2) the page draws it with no call yet and asks no release for it, and the structure verdict is the clean pass's" "1|✅|1" \
  "$(printf '%s\n' "$FST_DEC" | /usr/bin/grep -F "${FST_SAID%.}" | gc 'S2 .*(no call yet)')|$(cv_mark structure)|$(fc_decision 'is not asked: ' | gc -F "$FST_A#1 has no call yet: ")"
fst_call() { printf 'run/v1|ev=finding|ref=%s|%s|at=%s\n' "$FST_A#1" "$1" "$2" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"; fst_stand | awk -v r="$FST_A#1" '$1 == r { print $4 }'; }  # <fields> <at> -> where it stands after
expect_eq "(fst2b) with a sentence stated and no call it stands still; called to fix it stands to fix, and the release waits on the fix" "unweighed|fix|1" \
  "$(fst_call 'stated=A probe is lost.' 2026-10-12T14:50:00Z)|$(fst_call 'to=fix|by=orchestrator|why=cheap' 2026-10-12T14:51:00Z)|$(fc_page --preview; fc_decision 'is not asked: ' | gc -F "$FST_A#1 is called to fix and no fix of it has landed")"
expect_eq "(fst3) the clean pass closes the waive ask, as the judge reads the question covered; the finding stands on its own (fst1, fst2)" "0" "$(fc_owed | gc -x 'waive:structure')"
rm -f "$FC_REC"/critic-structure*.md "$FC_REC"/release-approval-*.md "$(roster_of "$RFC")"

# A restated finding keeps its earlier id's sentence and fix.
FST_C=record/wave-x/critic-adversarial.md; FST_D=record/wave-x/critic-adversarial-2.md
FST_CS='A stale cache can serve you an old page.'
fst_rec critic-adversarial adversarial fail 'findings: 3' 'finding: 1 S3 on lib/x.sh:1 the cache keeps an old page' "sentence: 1 $FST_CS" \
  'finding: 2 S2 on lib/x.sh:2 the writer drops its error' 'shown: 2 cat lib/x.sh' 'finding: 3 S2 on lib/x.sh:3 the lock is never freed' 'shown: 3 cat lib/x.sh'
fst_rec critic-adversarial-2 adversarial fail 'findings: 3' 'finding: 1 S3 on lib/x.sh:1 the cache keeps an old page' \
  'finding: 2 S2 on lib/x.sh:2 the writer loses its error' 'shown: 2 cat lib/x.sh' "restates: 2 $FST_C#2" \
  'finding: 3 S2 on lib/x.sh:3 the lock leaks' 'shown: 3 cat lib/x.sh' "restates: 3 $FST_C#3"
FC_F6="$(s57_commit "$RFC" lib/x.sh 'T6: the writer reports its error')"
fc_published T6 "$FC_F6" > "$FC_SEED"
FST_EV="$FC_GOOD
$(fc_line review "$FC_C" 2026-10-12T12:30:00Z "$FST_C" adversarial w-read flag piece)
run/v1|ev=finding|ref=$FST_C#1|severity=S3|reach=on|to=deferred|title=the cache keeps an old page|at=2026-10-12T12:31:00Z
run/v1|ev=born|row=T6|reason=review S2 on|finding=$FST_C#2|at=2026-10-12T12:45:00Z
$(fc_line review "$FC_F6" 2026-10-12T14:30:00Z "$FST_D" adversarial w-read fail piece)
$(fr_call "$FST_D#2" fix orchestrator 2026-10-12T14:31:00Z)"
fc_plan "$FST_EV" "" fc_t6_row
poke "$RFC" finding-move "$FST_C#1" stated "$FST_CS"; FST_R3="$RC"
FST_ST="$(fst_stand)"
fst_ids() { printf '%s\n' "$1" | awk '/critic-adversarial/ { print $1 }' | paste -sd'|' -; }  # <standing> -> its adversarial ids
fst_d2() { printf '%s\n' "$1" | /usr/bin/grep -F "$FST_D#2 " | awk '{ print $1, $2, $3, $4 }'; }  # <standing> -> the second pass's #2 rating
expect_eq "(fst4) precondition: the earlier id's sentence is stated (exit 0), and the standing list holds the newest pass's three findings" "0|3" \
  "$FST_R3|$(printf '%s\n' "$FST_ST" | gc critic-adversarial-2)"
expect_eq "(fst5) each restated finding stands once, by its newest id, by its title or by the link under a new title" "$FST_D#1|$FST_D#2|$FST_D#3" "$(fst_ids "$FST_ST")"
expect_eq "(fst6) the restated deferral carries the sentence stated on its earlier id" "${FST_CS} rc=0" "$(fst_said "$FST_D#1")"
FST_D2="$(fst_d2 "$FST_ST")"; fc_plan "$FST_EV" "s/=$FC_F6|evidence/=$FC_C|evidence/" fc_t6_row
expect_eq "(fst7) the finding restated by link, which a landed row fixed on its earlier id, reads fixed to a pass read before the fix, and stands to one read at it" \
  "$FST_D#2 S2 on fixed~$FST_D#2 S2 on fix" "$(fst_d2 "$(fst_stand)")~$FST_D2"
/usr/bin/grep -v '^restates:' "$FC_REC/critic-adversarial-2.md" > "$FC_REC/fst.md"; mv "$FC_REC/fst.md" "$FC_REC/critic-adversarial-2.md"; FST_ST="$(fst_stand)"
expect_eq "(fst8) with no link, two titles are two findings: the earlier lock finding stands beside the later, and the fix leaves the later open" \
  "$FST_D#1|$FST_D#2|$FST_D#3|$FST_C#3~$FST_D#2 S2 on fix" "$(fst_ids "$FST_ST")~$(fst_d2 "$FST_ST")"
fc_reset; fc_unpage "$FC_SEED" "$FC_REC"/critic-adversarial*.md

section "§SLOW-RECORD: the release approval prints each suite past the limit with its seconds, in the tick's sentence, until it next runs under it (AC-38.2, AC-27.1)"
# fails-when: the `slow-suite` fact is not emitted or not recorded; line_slow_open takes a discarded verdict's time, or
# keeps a suite a later run brought under the limit; or the page or tick spells the sentence itself. The limit is one
# second, as tests/slow-suite.test.sh sets it.
export BIONIC_LINE_SUITE_BAR=1
sl_v() { printf 'run/v1|ev=verdict|row=T1|commit=%s|suite=tests/%s|result=%s|log=-|actual=%s|at=2026-10-12T10:%s:00Z\n' "$FC_C" "$@"; }
sl_draw() {  # <events> -> SL_REC, the slow suites the page prints; SL_TICK, the tick's slow lines
  fc_plan "$FC_GOOD
$1"; fc_page; SL_REC="$(fc_facts slow-suite)"
  SL_TICK="$(sd_tick | sed -n 's/^poker: \(slow .*\)/\1/p')"
}
sl_line() { printf '%s\n' "$1" | /usr/bin/grep -F "slow $2 "; }  # <lines> <suite file> -> its line
SL_EVS="$(sl_v b.test.sh green 5 31; sl_v c.test.sh green 0 32; sl_v d.test.sh green 7 33)"
sl_draw "$SL_EVS"
expect_eq "sl0 precondition: the acting print (exit 0) holds the two slow suites; the tick names a slow suite" \
  "0|2|yes" "$FC_RC|$(printf '%s\n' "$SL_REC" | gc .)|$(fc_has "$SL_TICK" 'slow ')"
expect_eq "sl1 the record names b at its 5 s and d at its 7 s, and not c, which ran under the limit" "yes|yes|" \
  "$(fc_has "$SL_REC" 'slow b.test.sh 5s at its last landing')|$(fc_has "$SL_REC" 'slow d.test.sh 7s at its last landing')|$(fc_has "$SL_REC" 'c.test.sh')"
expect_eq "sl2 the record's line for b is the tick's line for b, one sentence (the line read is non-empty)" "yes|$(sl_line "$SL_TICK" b.test.sh)" \
  "$([ -n "$(sl_line "$SL_REC" b.test.sh)" ] && echo yes)|$(sl_line "$SL_REC" b.test.sh)"
sl_draw "$SL_EVS
$(sl_v b.test.sh discarded 0 34; sl_v c.test.sh discarded 9 35; sl_v d.test.sh green 0 36)"
expect_eq "sl3 later, a discarded b and c move no time and d runs under the limit: the record still names b at 5 s, and neither c nor d" \
  "0|yes||" "$FC_RC|$(fc_has "$SL_REC" 'slow b.test.sh 5s')|$(fc_has "$SL_REC" 'c.test.sh')|$(fc_has "$SL_REC" 'd.test.sh')"
unset BIONIC_LINE_SUITE_BAR

section "§SHOWN: a page before its asks, withdrawn when early"
wf_card; ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" release-approval "$PFC" ) 2>&1 | true
expect_eq "SH-1 a draw cut off by its reader leaves its page" "release-approval-$FC_H8.md" "$(fc_pages)"
fc_ask budget:tests 'tests over'; fc_page
expect_eq "SH-2 drawn again, the page lists the budget's ask, not its own" "0|1" "$FC_RC|$(fc_out gc 'Asked of you')"
fc_reset; fc_unpage

section "§PROVEN: the release is approved and leaves the machine only on a proven version, and a refusal names the follower's state and the next step (AC-4.1)"
# fails-when: release goes on over a version no whole run proves, or a refusal names no follower state;
# a version a whole run proves is refused.
pv_plan() { fc_plan "$1
$(fc_reads "$FC_C")"; }  # <events> -> the run at the working head with its readings
pv_has() { local r; r="$(fc_has "$1" "$2")"; printf '%s' "${r:-no}"; }  # <haystack> <needle> -> yes or no
pv_signed() { printf 'run/v1|ev=approval|key=release|head=%s|by=me|said=ship|at=2026-10-12T14:00:00Z\n' "${1:-$FC_R}" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"; }  # [<head>] -> the log holds an approval of the release at the working head
pv_ap() { fc_relask; fc_release; }  # -> the release tried
FC_PVF="run/v1|ev=follow|head=$FC_R|result=red|log=record/wave-x/follow-$FC_R.log|red=a.test.sh|at=2026-10-12T12:50:00Z"
pv_plan "$(fc_floor "$FC_B")"; pv_ap
expect_eq "PV-1 AC-4.1 a whole run behind the working head, no follower started: release is refused (exit 1), none written, the follower's state and the next step named" "1|0|yes|yes" \
  "$RC|$(fc_nrel)|$(fc_has "$OUT" 'the follower not started')|$(fc_has "$OUT" 'the next tick starts it')"
pv_plan "$(fc_floor "$FC_B")
$FC_PVF"; pv_ap
expect_eq "PV-2 …a red result of the follower at that head: refused, naming it red and on which file" "1|0|yes" "$RC|$(fc_nrel)|$(fc_has "$OUT" "red at ${FC_R:0:8} on a.test.sh")"
pv_plan "$(fc_floor "$FC_B")"
PV_LOCK="$(fc_lib '. "$1/line.sh"; . "$1/follow.sh"; _follow_lock "$(line_record "$2")"')"; mkdir -p "$PV_LOCK"; printf '%s:\n' "$$" > "$PV_LOCK/holder"; printf '%s\n' "$FC_R" > "$PV_LOCK/head"
pv_ap
rm -rf "$PV_LOCK"
expect_eq "PV-3 …a follower running at it: refused, naming it running and to ask again when it has finished" "1|0|yes|yes" \
  "$RC|$(fc_nrel)|$(fc_has "$OUT" "the follower runs at ${FC_R:0:8}")|$(fc_has "$OUT" 'ask again when it has finished')"
pv_plan "$(fc_floor "$FC_B")"; pv_signed
fc_release
expect_eq "PV-4 release over that version, an approval of it in the log: refused (exit 1) on the version, nothing pushed" "1|yes|no" "$RC|$(fc_has "$OUT" 'leaves the machine only on a proven version')|$(pv_has "$OUT" 'no remote named origin')"
fc_plan "$FC_GOOD"; pv_signed
fc_release
expect_eq "PV-5 …a whole run at the head proves it: release is not refused on the version, and goes on to the next step, which ends at the missing remote with nothing pushed" "no|yes" \
  "$(pv_has "$OUT" 'only on a proven version')|$(pv_has "$OUT" 'no remote named origin')"
# fails-when: the release is approved with a change no reviewer has read, or the refusal names no range and no record.
PV_D="$(s57_commit "$RFC" lib/x.sh 'T4: a change after the reads')"
fc_plan "$(fc_floor "$PV_D")
$(fc_reads "$FC_C")"; pv_ap
expect_eq "PV-7 AC-17.3 a whole run proves the head, and the reviews read to C alone: release is refused (exit 1), none written, naming the unread range and the record that reads it" \
  "1|0|yes|yes" "$RC|$(fc_nrel)|$(pv_has "$OUT" "${FC_C:0:8}..${PV_D:0:8}")|$(pv_has "$OUT" 'record/wave-x/adversarial')"
fc_page --preview
expect_eq "PV-7b …and the page asks no release, saying why" "yes" "$(fc_has "$(printf '%s' "$FC_OUT" | tr '\n' ' ' | tr -s ' ')" "is not asked: a change is unread")"
# fails-when: a proven version whose tests carry a file whose header says timed is asked or released with no
# green timed run at it (PV-8 to PV-10), or with a red one (PV-11); or one with a green timed run is still refused (PV-12).
printf '#!/bin/bash\nexit 0\n' > "$RFC/tests/run.sh"
printf '#!/bin/bash\n# tests/t.test.sh — holds a clock against a limit.\n%s\nexit 0\n' "# $(printf timed)" > "$RFC/tests/t.test.sh"
( cd "$RFC" && git add tests/run.sh tests/t.test.sh && git commit -qm 'T1: the runner and a timed file' ) >/dev/null 2>&1; FC_T="$(git -C "$RFC" rev-parse HEAD)"
pv_timed() { fc_line timed "$FC_T" 2026-10-12T12:40:00Z "record/wave-x/timed-$FC_T.log|rc=$1${2:+|owed=$2}"; }  # <rc> [<owed>] -> the follower's timed proof at FC_T
PV_T="$(fc_floor "$FC_T")
$(fc_reads "$FC_T")"
fc_plan "$PV_T"; pv_ap
expect_eq "PV-8 AC-4.2 a version a whole run proves, its tests holding a timed file with no timed run: release is refused (exit 1), none written, naming the timed files and when they run" \
  "1|0|yes|yes" "$RC|$(fc_nrel)|$(fc_has "$OUT" "its timed files have no run at ${FC_T:0:8}")|$(fc_has "$OUT" 'they run alone on a quiet machine once no build task is open')"
fc_unpage; fc_plan "$PV_T"; fc_page
expect_contains "PV-9 …the page does not ask the release, and says why" "is not asked: the version ${FC_T:0:8} is not proven: its timed files have no run at ${FC_T:0:8}" "$FC_RC $(fc_out fc_flat) $FC_ERR"
fc_plan "$PV_T"; pv_signed "$FC_T"; fc_release
expect_eq "PV-10 …release over it, an approval of it in the log, is refused on the version naming the timed files, nothing pushed" "1|yes|no" \
  "$RC|$(fc_has "$OUT" "only on a proven version: the version ${FC_T:0:8} is not proven: its timed files have no run")|$(pv_has "$OUT" 'no remote named origin')"
fc_plan "$PV_T
$(pv_timed 1 t.test.sh)"; pv_ap
expect_eq "PV-11 …a red timed run at it: refused, naming the red file and its log" "1|0|yes" \
  "$RC|$(fc_nrel)|$(fc_has "$OUT" "its timed files ran red at ${FC_T:0:8} on t.test.sh (record/wave-x/timed-$FC_T.log)")"
fc_plan "$PV_T
$(pv_timed 0)"; pv_ap
expect_eq "PV-12 …a green timed run at it: release is not refused on the version, and goes on to the missing remote" "no|yes" \
  "$(pv_has "$OUT" 'only on a proven version')|$(pv_has "$OUT" 'no remote named origin')"
fc_reset; fc_unpage

section "§GROUNDS: one list says what holds a release, a bad result apart from a missing one"
# fails-when: a red is read at another version than the one judged (GR-4), or a red one of the three kinds is listed
# missing (GR-3, GR-7, GR-8, GR-10); a missing result is listed red: no run, pairs still due, a cause with no call, a
# fix not read again, a question never read, a range unread (GR-2, GR-5, GR-6, GR-10 to GR-13); a review whose every cause ships
# is held by the word fail (GR-9); facts that cannot be read pass for no ground (GR-14).
gr() { fc_lib 'release_grounds "$2" "$4"; echo "rc=$?"' "$1" | tr '\t\n' ' |'; }  # <head> -> the list and its rc, on one line
gr_names() { gr "$1" | tr '|' '\n' | cut -d' ' -f1,2 | tr '\n' '|'; }  # <head> -> each line's standing and name
GR_EV=record/wave-x/weighed.md; GR_ADV=review:adversarial
fc_plan "$FC_GOOD"
expect_eq "GR-1 nothing holds a proven version" "rc=1|" "$(gr "$FC_R")"
pv_plan "$(fc_floor "$FC_B")"
expect_regex "GR-2 no whole run: missing" '^missing whole .*the follower not started.*rc=0' "$(gr "$FC_R")"
pv_plan "$(fc_floor "$FC_B")
$FC_PVF"
expect_eq "GR-3 a failing test: a red" \
  "red whole the whole run is red at $FC_H8 on a.test.sh (record/wave-x/follow-$FC_R.log)|rc=0|" "$(gr "$FC_R")"
expect_eq "GR-4 …code past it: missing" "missing whole|missing range:evidence|missing range:adversarial|missing range:structure|rc=0|" "$(gr_names "$FC_F6")"
GR_LOG="$FC_REC/timed-$FC_T.log"; GR_M="$PV_T
$(pv_timed 1 't.test.sh|missed=tick,chain')"
printf 'timed: tick 10.47 10.4\ntimed: wall 5 5.7\ntimed: chain 2 <2\n' > "$GR_LOG"
fc_plan "$PV_T"
expect_eq "GR-5 no timed run: missing" "missing timed|rc=0|" "$(gr_names "$FC_T")"
fc_plan "$GR_M"
expect_eq "GR-6 its pairs due: missing" "missing timed|rc=0|" "$(gr_names "$FC_T")"
fc_plan "$GR_M
$(fc_line timed "$FC_T" 2026-10-12T12:41:00Z "record/wave-x/pairs.log|rc=0|owed=t.test.sh|of=record/wave-x/timed-$FC_T.log|pairs=5|why=tick is slower")"
GR_TOLD="red timed its timed files ran red at ${FC_T:0:8} on t.test.sh (record/wave-x"
GR_MISS="tick took 10.47 s, its limit 10.4; chain took 2 s, its limit <2"
expect_eq "GR-7 …its pairs read: a red" \
  "$GR_TOLD/pairs.log): $GR_MISS; they were measured again once, in 5 pairs: tick is slower|rc=0|" "$(gr "$FC_T")"
fc_plan "$PV_T
$(pv_timed 1 t.test.sh)"
expect_contains "GR-8 …no pairs can answer: a red" "$GR_TOLD/timed-$FC_T.log): $GR_MISS; they are not measured again" "$(gr "$FC_T")"
rm -f "$GR_LOG"
expect_contains "GR-8b …its log gone: said" "): their seconds could not be read; " "$(gr "$FC_T")"
gr_review() {  # <calls and later events> [<events before it>] -> PFC, adversarial's newest reading of two causes, its reviewer's word fail
  fr_causes "${FC_B:0:10}" "${FC_C:0:10}" adversarial flag piece "S2 on no lib/x.sh:1" "S2 on no lib/x.sh:2" | sed 's/^result: .*/result: fail/' > "$FC_REC/weighed.md"
  fc_plan "$FC_GOOD${2:+
$2}
$(fr_proof "$FC_C" "$GR_EV" adversarial fail piece 2026-10-12T12:30:00Z)
$1" "" fc_t6_row
}
gr_call() { fr_call "$GR_EV#$1" "$2" orchestrator "2026-10-12T12:4$1:00Z" "" "Writer $1 fails."; }  # <n> <fix|defer>
gr_review "$(gr_call 1 defer)
$(gr_call 2 defer)"
expect_eq "GR-9 every cause ships" "rc=1|" "$(gr "$FC_R")"
gr_review "$(gr_call 1 fix)"
expect_eq "GR-10 a cause to fix, one with no call" \
  "red $GR_ADV the adversarial review found: Writer 1 fails|missing $GR_ADV a cause its review found has no call yet|missing cause $GR_EV#2 has no call yet: session-poker.sh finding-move $GR_EV#2 fix|defer --why '<why>'|rc=0|" "$(gr "$FC_R")"
fc_release
expect_regex "GR-10b …release refuses, naming the cause to weigh" "REFUSED .*: $GR_EV#2 has no call yet: .* rc=1\$" "$(printf '%s' "$OUT" | tr '\n' ' ') rc=$RC"
gr_review "$(gr_call 1 fix)
$(gr_call 2 defer)"; fc_release
expect_regex "GR-10c …each called, release refuses on the one to fix" 'question adversarial \([^()]*Writer 1 fails\) is not passed.* rc=1$' "$(printf '%s' "$OUT" | tr '\n' ' ') rc=$RC"
# fails-when: a cause called to fix after the person waived its question is waived with it, or one they waived holds the release.
gr_waived() { gr_review "$(gr_call 2 defer)
run/v1|ev=finding|ref=$GR_EV#1|to=fix|by=orchestrator|why=w|at=2026-10-12T12:$1:00Z
run/v1|ev=waiver|question=adversarial|head=$FC_R|by=Pat|why=w|at=2026-10-12T12:50:00Z"; gr "$FC_R"; }  # <minute of the call to fix> -> the list
expect_eq "GR-10d the person's waiver of the question answers a call to fix made before it, and none made after it" \
  "rc=1||missing cause $GR_EV#1 is called to fix and no fix of it has landed|rc=0|" "$(gr_waived 45)|$(gr_waived 55)"
# fails-when: a cause of an older reading called to fix is listed missing once a newer reading of its question fails, so the
# bad result it is part of cannot be released over; the review's words leave it out; one the person waived holds.
gr_older() { fr_causes "${FC_B:0:10}" "${FC_C:0:10}" "${2:-adversarial}" fail piece "S3 on no lib/y.sh:1" | sed 's/writer 1 drops its error/a reader hangs/; s/A save can/A read can/' > "$FC_REC/older.md"
  gr_review "$(gr_call 1 fix)
$(gr_call 2 defer)${1:+
$1}" "$(fr_proof "$FC_C" record/wave-x/older.md "${2:-adversarial}" fail piece "2026-10-12T${3:-12:20}:00Z")
$(fr_call record/wave-x/older.md#1 fix orchestrator 2026-10-12T12:21:00Z "" "Older fails.")"; gr "$FC_R"; }  # [<later event> [<question> <hour:minute of the older reading>]] -> the list
expect_eq "GR-10e a cause of an older reading called to fix is part of what its failing question found, until the person waives it" \
  "red $GR_ADV the adversarial review found: Writer 1 fails; Older fails|rc=0||rc=1|" \
  "$(gr_older)|$(gr_older "run/v1|ev=waiver|question=adversarial|head=$FC_R|by=Pat|why=w|at=2026-10-12T12:50:00Z")"
# fails-when: a cause called to fix is left out of the bad result, or listed missing, when its question was the run's first registered.
gr_first() {  # [older] -> GR-10e's list, or the newest reading's alone, adversarial's first reading registered before any other question's
  local FC_GOOD="$(sed '/|evidence=record\/wave-x\/adversarial\.md|/s/T12:00:00Z$/T11:30:00Z/' <<< "$FC_GOOD")"
  if [ -n "${1:-}" ]; then gr_older; else gr_review "$(gr_call 1 fix)
$(gr_call 2 defer)"; gr "$FC_R"; fi; }
expect_eq "GR-10f the first registered question failed: the cause of its newest reading is named, and an older reading's with it" \
  "red $GR_ADV the adversarial review found: Writer 1 fails|rc=0||red $GR_ADV the adversarial review found: Writer 1 fails; Older fails|rc=0|adversarial" \
  "$(gr_first)|$(gr_first older)$(gr_first >/dev/null; fc_lib '_proof_reviews_load "$2"; printf "%s\n" "${_PROOF_REVIEWS%%$'\''\n'\''*}"' | cut -f7)"
# fails-when: a cause another question found is told as part of what the failing one found.
expect_eq "GR-10g a cause of another question, which has passed since, is listed on its own" \
  "red $GR_ADV the adversarial review found: Writer 1 fails|missing cause record/wave-x/older.md#1 is called to fix and no fix of it has landed|rc=0|" \
  "$(gr_older "" structure 11:20)"
fc_unpage "$FC_REC/older.md"
fc_published T6 "$FC_F6" > "$FC_SEED"
gr_review "$(gr_call 1 fix)
$(fr_born T6 "$GR_EV#1" 2026-10-12T12:45:00Z)
$(gr_call 2 defer)
$(fc_floor "$FC_F6")"
rm -f "$FC_SEED"; GR_OUT="$(gr "$FC_F6")"
expect_contains "GR-11 a fix not read again" "missing $GR_ADV each finding is fixed" "$GR_OUT"
expect_contains "GR-12 a range unread: missing" "missing range:structure no structure review has read ${FC_C:0:8}..${FC_F6:0:8}" "$GR_OUT"
# fails-when: release goes on over a question no review has read, or its refusal names no question or no command.
fc_plan "$(printf '%s\n' "$FC_GOOD" | /usr/bin/grep -v '|question=structure|')"; fc_release
expect_regex "GR-13 a question never read: refused, with the command" \
  'structure \(no review has read it in full\) is not passed.*Dispatch the structure review.*sh brief .* 1 0$' "$(printf '%s' "$OUT" | tr '\n' ' ') $RC $(fc_nrel)"
fc_plan "$FC_GOOD" '/^base-sha: /d'; fc_release
expect_eq "GR-14 facts unread" "rc=2|0|1|0" \
  "$(gr "$FC_R")$(fc_lib 'proof_unproven "$2" "$3" "$4" >/dev/null; echo "$?"' "$FC_R")|$((RC != 0))|$(fc_nrel)"
# fails-when: a bad result the person released over still holds the release (GR-15 to GR-17), the step or the commit gate (GR-18),
# or one on a later version of code (GR-19); another result of its kind passes under the old yes (GR-20, GR-24); a missing result is
# let go with it (GR-21, GR-22); a red nobody released over is due a timed run, or one they did is not (GR-22, GR-23).
gr_over() {  # <ground> <head> <minute> -> the decision that showed that bad result, and the waiver its yes wrote
  printf 'run/v1|ev=decision|d=D%s|verb=put|over1=%s %s failed|at=2026-10-12T13:%s:00Z\n' "$3" "$1" "${1#review:}" "$3"
  printf 'run/v1|ev=waiver|ground=%s|%shead=%s|by=Pat|why=we ship it|via=D%s|at=2026-10-12T13:%s:30Z\n' "$1" "$(case "$1" in (review:*) echo "question=${1#*:}|" ;; esac)" "$2" "$3" "$3"
}
gr_goes() { fc_release; echo "$(gr "$1")$(pv_has "$OUT" 'no remote named origin')"; }  # <head> -> the list, and whether release goes on to the push
GR_RED="$(fc_floor "$FC_B")
$(fc_reads "$FC_C")
$FC_PVF"
fc_plan "$GR_RED"; GR_OUT="$(fc_lib 'proof_whole_text "$2" "$3" "$4"' "$FC_R")"
expect_eq "GR-15 a red whole run holds the release until the person releases over it, and then release goes on" "red whole|rc=0|no|rc=1|yes" \
  "$(gr_names "$FC_R")$(fc_release; pv_has "$OUT" 'no remote named origin')|$(fc_plan "$GR_RED
$(gr_over whole "$FC_R" 01)"; gr_goes "$FC_R")"
gr_review "$(gr_call 1 fix)
$(gr_call 2 defer)
$(gr_over "$GR_ADV" "$FC_R" 02)"
expect_eq "GR-16 …a failed review the same" "rc=1|yes" "$(gr_goes "$FC_R")"
git -C "$RFC" reset -q --hard "$FC_T"; fc_plan "$PV_T
$(pv_timed 1 t.test.sh)
$(gr_over timed "$FC_T" 03)"
expect_eq "GR-17 …and a red timed run" "rc=1|yes" "$(gr_goes "$FC_T")"
fc_reset
GR_NEVER="$(fc_reads "$FC_C")
$FC_PVF"
gr_state() { fc_lib 'facts_state "$2" "$4" | sed -n "s/^regression.//p"; proof_floor_absent "$2" || echo ran; proof_whole_text "$2" "$3" "$4"' "$1" | tr '\t\n' ' |'; }  # <head> -> the regression, whether a run is on record, its words
fc_plan "$GR_NEVER"; GR_OUT="$(gr_state "$FC_R")"; fc_plan "$GR_NEVER
$(gr_over whole "$FC_R" 01)"
expect_eq "GR-18 released over, the whole run holds no step and no commit, though none ever passed, and is said red" \
  "absent|no regression proof on this plan yetnone||covered|ran|red at ${FC_R:0:8}, released over by Pat|" "$GR_OUT|$(gr_state "$FC_R")"
GR_DOC="$(s57_commit "$RFC" README.md 'a note')"; GR_X="$(s57_commit "$RFC" lib/x.sh 'T7: more code')"
expect_eq "GR-19 prose past that version keeps the yes, and code past it does not" "|missing whole|missing range:evidence|missing range:adversarial|missing range:structure" \
  "$(gr_names "$GR_DOC" | /usr/bin/grep -o whole)|$(gr_names "$GR_X" | sed 's/|rc=0|$//')"
fc_reset; fc_plan "$GR_RED
$(gr_over whole "$FC_R" 01)
${FC_PVF/red=a.test.sh|at=2026-10-12T12:50/red=b.test.sh|at=2026-10-12T13:10}"
expect_eq "GR-20 another red result after the yes is not covered by it" "red whole|rc=0|" "$(gr_names "$FC_R")"
git -C "$RFC" reset -q --hard "$FC_T"; GR_TWO="$PV_T
$(pv_timed 1 t.test.sh)
$(gr_over timed "$FC_T" 03)
$(gr_over "$GR_ADV" "$FC_T" 02)"
gr_ship() { fc_lib 'release_over "$2" "$4"' "$FC_T" | sed 's/ — .*//' | tr '\n' '|'; }  # -> each bad result a release at FC_T names
fc_plan "$GR_TWO"; GR_OUT="$(gr_ship)"; fc_plan "$GR_TWO
$(fc_line timed "$FC_T" 2026-10-12T14:00:00Z "record/wave-x/timed-2.log|rc=1|owed=u.test.sh")
$(fc_line review "$FC_T" 2026-10-12T14:01:00Z record/wave-x/adversarial-2.md adversarial w-read pass whole)"
expect_eq "GR-24 …nor another timed run or reading: the red run holds the release again, and neither is named as shipped with" \
  "- Released over: timed failed|- Released over: adversarial failed|/red timed|rc=0|/" "$GR_OUT/$(gr_names "$FC_T")/$(gr_ship)"
fc_reset
fc_plan "$(printf '%s\n' "$GR_RED" | /usr/bin/grep -v '|question=structure|')
$(gr_over whole "$FC_R" 01)"; fc_release
expect_eq "GR-21 a review never read holds the release beside a result released over" "missing review:structure|rc=0|1|0" "$(gr_names "$FC_R")$RC|$(fc_nrel)"
git -C "$RFC" reset -q --hard "$FC_T"
gr_due() { fc_lib '. "$1/follow.sh"; _follow_due "$2" "$3" || echo none'; }  # -> the run the follower owes
GR_RED="$(fc_floor "$FC_B")
$(fc_reads "$FC_T")
${FC_PVF//$FC_R/$FC_T}"
fc_plan "$GR_RED"; GR_OUT="$(gr_due)"; fc_plan "$GR_RED
$(gr_over whole "$FC_T" 01)"; fc_release
expect_eq "GR-22 past a red whole run released over, the timed files with no result hold the release, and are due their run" \
  "missing timed|rc=0|1|0|timed $FC_T" "$(gr_names "$FC_T")$RC|$(fc_nrel)|$(gr_due)"
expect_eq "GR-23 …and are due none past a red one nobody released over" none "$GR_OUT"
fc_reset
fc_unpage "$FC_REC/weighed.md"

section "§OVERTURNED: the person's word turns a call round: a cause they call to fix holds the release, and one they call to ship joins the Known limits (AC-6.2)"
# fails-when: a cause the person calls to fix still ships, or no fix row is printed for it; one they call to ship stays out of the
# Known limits, or its open fix task is dropped, or not named with the command that drops it and each other cause it fixes; a later call of the orchestrator's replaces theirs.
ov_kl() { fc_in "$POKER" pr-facts 2>/dev/null | gc -x -- '- Writer 1 fails.'; }  # -> 1 when the Known limits hold the cause's sentence
ov_n() { gc "|ev=finding|ref=$GR_EV#1|" "$FC_LOG"; }  # -> the calls the log holds on the cause
ov_turn() {  # <fix|defer> -> the person's call on the cause, typed at the prompt: OV_SAID its words, OV_T its exit and the log's line of it; OV_L each later call of the orchestrator's, and the lines those wrote
  local c n
  poke "$RFC" finding-move "$GR_EV#1" "$1" --why 'my word' --starter person; OV_SAID="$OUT"
  OV_T="$RC|$(gc "|ref=$GR_EV#1|to=$1|by=$GIT_AUTHOR_NAME|" "$FC_LOG")"; n="$(ov_n)"; OV_L=""
  for c in fix defer; do poke "$RFC" finding-move "$GR_EV#1" "$c" --why x; OV_L="$OV_L$RC$(fc_has "$OUT" "; the person's call stands")|"; done
  OV_L="$OV_L$(( $(ov_n) - n ))"
}
gr_review "$(gr_call 1 defer)
$(gr_call 2 defer)"
OV_B="$(gr "$FC_R")$(ov_kl)"; ov_turn fix; OV_G="$(gr "$FC_R")$(ov_kl)"; poke "$RFC" task-add --findings "$GR_EV"; OV_ROW="$(printf '%s\n' "$OUT" | gc '^| T7 | .* Fix weighed#1\. ')"; fc_release
expect_eq "OT-1 shipped to fix: a cause that shipped, in the Known limits, is called to fix by the person (exit 0, the call theirs): its review fails again, its sentence leaves the Known limits, a fix row is printed, and the release is refused" \
  "rc=1|1~0|1~red $GR_ADV the adversarial review found: Writer 1 fails|rc=0|0~1~1yes" \
  "$OV_B~$OV_T~$OV_G~$OV_ROW~$RC$(fc_has "$OUT" 'REFUSED — the review question adversarial ')"
expect_eq "OT-2 …and a later call of the orchestrator's, to fix it or to ship it, is refused (exit 1) naming the person's, and writes nothing" "1yes|1yes|0" "$OV_L"
ov_fix() { gr_review "$(gr_call 1 fix)
$(fr_born T6 "$GR_EV#1" 2026-10-12T12:45:00Z)
$(gr_call 2 defer)${1:+
$1}"; }  # [<later event>] -> the cause called to fix by the orchestrator, T6 its fix task
ov_named() { printf '%s\n' "$OV_SAID" | gc "T6 is its open fix task${1:-}, and this call drops none: .*session-poker.sh task-add T6 --drop --why '<why>'"; }  # [<words on its other causes>] -> 1 when the call names T6 so
ov_fix; OV_B="$(gr_names "$FC_R")$(ov_kl)"; ov_turn defer
expect_eq "OT-3 fix to shipped: a cause held to its open fix task is called to ship by the person (exit 0, the call theirs): it joins the Known limits and holds no release, and the call names that task with the command that drops it, and drops none" \
  "red $GR_ADV|rc=0|0~0|1~rc=1|1~1~0" "$OV_B~$OV_T~$(gr "$FC_R")$(ov_kl)~$(ov_named)~$(gc '|ev=drop|' "$FC_LOG")"
expect_eq "OT-4 …and a later call of the orchestrator's is refused there too" "1yes|1yes|0" "$OV_L"
ov_fix 'run/v1|ev=drop|row=T6|why=w|at=2026-10-12T12:46:00Z'; ov_turn defer
expect_eq "OT-5 a fix task dropped already is not named" "0|1~0" "$OV_T~$(ov_named)"
gr_review "$(gr_call 1 fix)
$(gr_call 2 fix)
$(fr_born T6 "$GR_EV#1,$GR_EV#2" 2026-10-12T12:45:00Z)"; ov_turn defer
expect_eq "OT-6 a fix task born of two causes is named with the other one, which holds the release still" "0|1~1~red $GR_ADV|rc=0|" \
  "$OV_T~$(ov_named ", which fixes $GR_EV#2 too")~$(gr_names "$FC_R")"
fc_unpage "$FC_REC/weighed.md"

section "§NUMBERS-AS-PRINTED: the release's numbers are printed by release-approval and the print's first line says to show them as printed (REQ-29 AC-29.2)"
# fails-when: the print does not open on how it is shown, or a page states it too; the page names a number the print lacks; a
# standing waiver goes unsaid in it.
NA_PAGES="skills/canonical-sdlc/steps/8.md agents-src/templates/skills/canonical-sdlc/steps/8.md.tmpl"
na_said() {  # <page> -> the page's paragraph that names release-approval, one line
  awk 'index($0, "`session-poker.sh release-approval`") { print; exit }' "$BIONIC_HOOKS_DIR/../$1" 2>/dev/null
}
# Each number the page names, and the line of the print that carries it.
NA_NUMBERS="tasks landed	 of [0-9]+ tasks landed
criteria proved	 of [0-9]+ criteri(on|a) proved
findings	^findings: [0-9]+$"
na_numbers() {  # <page paragraph> <print> -> per number, whether the page names it and the print carries it
  local n re h
  while IFS=$'\t' read -r n re; do
    h="$(fc_has "$1" "$n")"; printf '%s:%s:%s ' "$n" "${h:-no}" "$(printf '%s\n' "$2" | /usr/bin/grep -cE -- "$re")"
  done <<< "$NA_NUMBERS"
}
fc_plan "$FC_GOOD"; fc_page --preview; NA_OUT="$FC_OUT"
NA_WANT="tasks landed:yes:1 criteria proved:yes:1 findings:yes:1 "
for pg in $NA_PAGES; do
  NA_SAID="$(na_said "$pg")"
  expect_eq "NA-1 $pg says where the way to show the print is read, and does not state it" "yes||" \
    "$(fc_has "$NA_SAID" 'Its first line says how to show it')|$(fc_has "$NA_SAID" 'whole print')|$(fc_has "$NA_SAID" 'fenced')"
  expect_eq "NA-2 …each number it names, release-approval prints over a run" "0|$NA_WANT" "$FC_RC|$(na_numbers "$NA_SAID" "$NA_OUT")"
done
NA_HOW='the whole print to the person in one fenced block, every line as printed, before the decision and any other words, which restate no number from it'
NA_SAID="$(/usr/bin/grep -F '`release-approval` prints' "$BIONIC_HOOKS_DIR/../skills/decision/SKILL.md")"
expect_eq "NA-7 the preview and the real print open on the whole rule, and the decision page points at it and states none of it" "yes|yes|yes||" \
  "$(fc_has "${NA_OUT%%$'\n'*}" "show: $NA_HOW")|$(fc_has "${FC_GOOD_OUT%%$'\n'*}" "show: $NA_HOW")|$(fc_has "$NA_SAID" 'its first line says how to show them')|$(fc_has "$NA_SAID" 'whole print')|$(fc_has "$NA_SAID" 'fenced')"
NA_M="$TMPROOT/na-mut"; fc_copy "$NA_M"
sed "s/printf '%d of %d tasks landed'/printf ''/" "$BIONIC_HOOKS_DIR/poker/plan.sh" > "$NA_M/hooks/poker/plan.sh"
NA_MOUT="$( ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$NA_M/hooks/session-poker.sh" release-approval --preview "$PFC" ) 2>/dev/null)"
expect_eq "NA-3 with the count of tasks landed planted out of a copy, its print still draws and the number the page names is missing from it" \
  "1|yes|tasks landed:yes:0 criteria proved:yes:1 findings:yes:1 " \
  "$(cmp -s "$BIONIC_HOOKS_DIR/poker/plan.sh" "$NA_M/hooks/poker/plan.sh" && echo 0 || echo 1)|$(fc_has "$NA_MOUT" 'title: ')|$(na_numbers "$(na_said skills/canonical-sdlc/steps/8.md)" "$NA_MOUT")"
na_w() { printf 'run/v1|ev=waiver|question=%s|head=%s|at=2026-10-12T%s:30:00Z\n' "$@"; }
NA_W='waived by you, 2026-10-12 2:30 PM'
fc_plan "$(printf '%s\n' "$FC_GOOD" | /usr/bin/grep -v '|question=')
$(na_w evidence "$FC_C" 12; na_w adversarial "$FC_B" 12)
run/v1|ev=drop|row=T3|why=x|at=2026-10-12T14:00:00Z"; TZ=UTC-2 fc_page --preview
expect_eq "NA-6 the dropped are counted, when any" "1|0" "$(fc_facts title | gc ' 2 of 3 tasks landed, 1 dropped$')|$(gc dropped <<< "$NA_OUT")"
expect_eq "NA-4 a waived unread question says so in local time, and code past it" "0|1|1|1" \
  "$FC_RC|$(fc_facts review | gc -x "➖ evidence — $NA_W")|$(fc_facts review | gc -x "➖ adversarial — $NA_W, not covered at this head")|$(fc_facts review | gc -x '❔ structure — not read yet')"
fc_plan "$FC_GOOD
$(na_w adversarial "$FC_C" 11; na_w evidence "$FC_C" 12)
$(fc_line review "$FC_C" 2026-10-12T12:10:00Z record/wave-x/evidence.md evidence w-read fail piece)"; TZ=UTC-2 fc_page --preview
expect_eq "NA-5 a waived failed reading says both; a waiver a reading follows is not said" "1|1" \
  "$(fc_facts review | gc "evidence — .* fail, .*, $NA_W\$")|$(fc_facts review | gc 'waived')"
fc_reset; fc_unpage

section "§VERDICT-SAID: the print opens on the verdict and the decisions owed, and ends on what a yes does (AC-18.8)"
# fails-when: the verdict or the end is left to the reader of the lines.
vs_page() {  # -> the verdict's word, whether the number owed is the decisions printed, the end's first words
  fc_out awk -v n="$(fc_decisions | gc -v 'is not asked: ')" 'NR == 2 && /^verdict: / { v = $2 } NR == 3 && /^you-owe: / { v = v "|" ($2 == n) }
    { l = $1 " " $2 " " $3 } END { print v "|" l }'
}
vs_not() {  # <id> <what stands in the way>
  expect_eq "$1 not ready: the verdict names '$2'" "Not|1|yes: what the|yes" "$(vs_page)|$(fc_has "$(fc_facts verdict)" "$2")"
}
fc_good
expect_eq "VS-1 ready, and all a yes does" "Ready:|1|yes: release 1.0.0|1" \
  "$(vs_page)|$(fc_facts yes | gc "approves $FC_H8, pushes .* pull request against main.* merge then asks you at .*permission screen")"
cp "$RFC/.bionic/config.yaml" "$TMPROOT/vs-cfg" 2>/dev/null; echo 'permission-screen: off' >> "$RFC/.bionic/config.yaml"
fc_plan "$FC_GOOD"; fc_page --preview; VS_OFF="$(fc_facts yes | gc 'merge then asks you at')"; seal_screen_yes "$RFC"; fc_page --preview
expect_eq "VS-1b an off alone leaves the merge asking you; one the person said yes to lets it run unasked (AC-29.4)" "1|1" "$VS_OFF|$(fc_facts yes | gc 'merge then runs unasked')"
mv "$TMPROOT/vs-cfg" "$RFC/.bionic/config.yaml" 2>/dev/null || rm -f "$RFC/.bionic/config.yaml"
fc_plan "$FC_GOOD" "" fc_owed_now; fc_ask budget:tests 'tests over'; fc_page --preview; vs_not VS-2 'not decided yet: AC-1.2'
fc_plan "$FC_GOOD
$(fc_spent evidence)
$(fc_line review "$FC_R" 2026-10-12T14:10:00Z record/wave-x/evidence.md evidence w-read fail piece)"; fc_page --preview; vs_not VS-3 'failing review: evidence'
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"; fc_page --preview; vs_not VS-4 'is not proven'
fc_plan "$(fc_floor "$FC_R")"; fc_page --preview; vs_not VS-5 "$(fc_facts early)"

section "§ONE-SCREEN: a run from its approvals to its merge opens one screen, and the print lists each waiver, raise and call first (AC-31.3)"
# fails-when: an act before the merge opens a screen, the merge opens none, or the print leaves a waiver, raise or call out.
OS_GH="$(trap - EXIT; WORLD_ROOT="$TMPROOT/w"; . "$RA_HERE/lib/rehearsal.sh" >/dev/null && rh_remote "$RFC" "$TMPROOT/os.git" main && rh_host "$TMPROOT/os" && printf %s "$RH_GHPATH")"
os_gate() {  # <command> -> what the gate says of it, nothing when it runs unasked
  jq -n --arg s "$SID" --arg c "$RFC" --arg x "$1" --arg u "toolu_os$RANDOM" '{session_id: $s, cwd: $c, hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: {command: $x}, tool_use_id: $u}' \
    | ( cd "$RFC" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/bash-walls.sh" 2>&1 ) \
    | jq -Rrs '(fromjson? | .hookSpecificOutput.permissionDecisionReason) // .'
}
os_do() {  # <command> -> put to the gate, then run
  local g; g="$(os_gate "$1")"; OS_ASKED="$OS_ASKED${g:+[$g]}"
  FC_OUT="$(cd "$RFC" && PATH="$OS_GH" CLAUDE_CODE_SESSION_ID="$SID" bash -c "$1" 2>&1)"; OS_RCS="$OS_RCS$?"
}
OS_P="bash $POKER"; OS_ASKED=""; OS_RCS=""
fc_plan "$CA_EVS" 's/^| Requirement |/& Surface |/;s/^| — | AC/| — | — | AC/;s/| T1 | — |/| T1 | tests\/x.test.sh new § X |/;s/^## Tasks$/## Goal\n\nShip x.\n\n&/' ra_rule; fc_on_log owed_approved_keep "$PFC"
for c in step1 step2; do fc_on_log owed_open --answers approved "approve:$c" "approve: $c" r >/dev/null; done
printf '# The fixture ships\n\n## Summary\n\nOne.\n\n## What changed\n\n- One.\n\n## Upgrade notes\n\nNone.\n' > "$FC_REC/pr-summary.md"
for c in 'approve step1' 'approve step2' 'approve plan' "waive AC-1.2 --why 'no host'" "waive structure --why 'read by hand'" \
  'approve raise overrun-tests --to 13000 --adds 10' release-approval; do os_do "$OS_P $c"; done
OS_PAGE="$FC_OUT"; os_do "$OS_P release 1.0.0"; OS_REL="$OS_ASKED"
os_do "$(printf '%s\n' "$FC_OUT" | sed -n 's/.*\(gh pr merge .*\)/\1/p')"
expect_eq "OS-1 every command went through, the last a merge" "000000000|1" \
  "$OS_RCS|$(git -C "$TMPROOT/os.git" rev-list --count --merges main)"
expect_eq "OS-2 the merge alone opened a screen, and a raise in dollars opens one" "|yes|yes" \
  "$OS_REL|$(fc_has "$OS_ASKED" 'Merge this pull request?')|$(fc_has "$(os_gate "$OS_P approve raise live-spend --to 500")" 'in dollars?')"
FC_OUT="$OS_PAGE"
expect_eq "OS-3 the waivers, the raises, then each other call, all before the first decision, and the yes stands for them" \
  "waiver no host,waiver read by hand,raise 2 to 3,person-raise 10000 to 12000,person-raise 12000 to 13000,repeat,fourth-fix,born,born,decision|1" \
  "$(fc_out sed -nE 's/^(waiver): .*: /\1 /p; s/^call: ([a-z-]*raise) .* ([0-9]+ to [0-9]+).*/\1 \2/p; s/^call: ([a-z-]+) .*/\1/p; s/^(decision): .*/\1/p' | awk '{ print } $1 == "decision" { exit }' | paste -sd, -)|$(fc_facts yes | gc 'stands for each waiver, raised limit and call')"

# A real run, frozen at the instant its release was asked: the 2.9.0 run, which owes one structure review past its last fix.
. "$(dirname "$0")/lib/frozen-run.sh"
FR="$TMPROOT/frozen"; mkdir -p "$FR"; EARLY_OUT="$TMPROOT/fr-early.out"; CELL_OUT="$TMPROOT/fr-cell.out"
frozen_run "$FR" || { echo "release-approval-3: the frozen run was not built" >&2; exit 1; }

section "§EARLY: a release approval asked before every review is read counts no criterion proved that the auditor left standing"
# fails-when: an early print, holding none of the gate's settles, counts a criterion proved, or confirmed by the person,
# while the auditor's finding on it stands, or names neither as missing.
frozen_draw "$FR" --preview > "$EARLY_OUT" 2> /dev/null
expect_eq "EARLY-0 precondition: the kept run is asked early, its structure review unread past the last fix" "1" \
  "$(gc -x 'early: structure unregistered at 37a5cc9b' "$EARLY_OUT")"
expect_eq "EARLY-1 the acceptance fact counts AC-12.1 and AC-33.3 not confirmed by the auditor and none confirmed by the person, and both are named missing" \
  "1|0|AC-12.1 AC-33.3" \
  "$(gc -x 'acceptance: ❔ acceptance — 81 of 84 criteria proved; 3 waived by you; yours, counted apart: 0 of 2 criteria proved; 2 not confirmed by the auditor' "$EARLY_OUT")|$(gc 'confirmed by you' "$EARLY_OUT")|$(sed -n 's/^miss: //p' "$EARLY_OUT" | paste -sd' ' -)"

section "§CELL: a Criterion cell holds criterion ids joined by commas; the design's parse refuses any other words, naming the cell"
# fails-when: the design's parse reads a spec whose Criterion cell holds words that are no criterion, so the cell is skipped
# or read as one name later; it refuses a cell naming two criteria; the release's decision for a criterion of a
# shared cell leaves out that row's approach, or names the pair as one criterion.
FR_SPEC="$FR/bionic/.bionic/docs/specs/epic-23-bionic-tech-debt/wave-60-read-the-log.spec.md"
# cell_read <cell> -> the Step 2 parse over a copy of the frozen spec with one Criterion cell reading <cell>: `rc=<exit>`
# and its refusal. The frozen spec's Test cells name no section, so the copy's each name a new one, as the put asks.
cell_read() {
  local c="$TMPROOT/cell.spec.md"
  awk -F'|' -v OFS='|' -v cell="$1" 'index($0, "| REQ-") == 1 && NF >= 8 { $6 = " `tests/run.sh --only x.test.sh` new § CELL → it holds " }
    { if (index($0, "| REQ-12 |") == 1) sub(/[|] AC-12[.]1 [|]/, "| " cell " |"); print }' "$FR_SPEC" > "$c"
  bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && { plan_read_doc step2 "$2" || { printf "%s\n" "$PLAN_DOC_ERR" >&2; exit 1; }; }' _ \
    "$FC_LIB" "$c" > /dev/null 2> "$TMPROOT/cell.err"; printf 'rc=%s\n' "$?"; cat "$TMPROOT/cell.err"
}
expect_eq "CELL-0 precondition: the frozen spec holds the AC-12.1 row, and its copy is read as written, exit 0" "1|rc=0" \
  "$(gc '^| REQ-12 | [^|]* | AC-12\.1 |' "$FR_SPEC")|$(cell_read 'AC-12.1')"
expect_eq "CELL-1 AC-11.2 a cell naming two criteria, with or without a blank after the comma, is read" "rc=0|rc=0" \
  "$(cell_read 'AC-12.1, AC-33.3')|$(cell_read 'AC-12.1,AC-33.3')"
for CELL_WORDS in 'see AC-12.1 and AC-33.3' 'AC-12.1 the page over wave 58' 'AC-12.1,'; do
  CELL_SAID="$(cell_read "$CELL_WORDS")"
  expect_eq "CELL-2 AC-11.2 a cell reading '$CELL_WORDS' is refused at the design's parse, naming its row and the cell" "rc=1|1" \
    "$(printf '%s\n' "$CELL_SAID" | head -1)|$(printf '%s\n' "$CELL_SAID" | gc -F "REQ-12: the Criterion cell '$CELL_WORDS'")"
done
# The release asked over the frozen run with one criterion moved into another's cell: each is its own decision, and
# each sentence names the shared row's approach.
CELL_APPROACH="2.8.0's card over wave 58's run, and each fixed line driven"
cell_decisions() { gc -E "^decision: [0-9]+\. AC-(12\.1|33\.3) \($CELL_APPROACH\)" "$1"; }
expect_eq "CELL-3 precondition: the kept run prints AC-12.1's decision with its row's approach, and AC-33.3's with its own" "1|1" \
  "$(cell_decisions "$EARLY_OUT")|$(gc -E '^decision: [0-9]+\. AC-33\.3 \(the numbers record read as text' "$EARLY_OUT")"
awk '{ if (index($0, "| REQ-33 |") == 1 && index($0, "| AC-33.3 |")) next
       if (index($0, "| REQ-12 |") == 1) sub(/[|] AC-12[.]1 [|]/, "| AC-12.1, AC-33.3 |"); print }' "$FR_SPEC" > "$TMPROOT/shared.spec.md" \
  && cp "$TMPROOT/shared.spec.md" "$FR_SPEC"
frozen_draw "$FR" --preview > "$CELL_OUT" 2>/dev/null; CELL_RC=$?
expect_eq "CELL-4 the frozen spec now holds the two criteria in one cell and no AC-33.3 row of its own, and the page prints, exit 0" "1|0|0" \
  "$(gc -F '| AC-12.1, AC-33.3 |' "$FR_SPEC")|$(gc -F '| AC-33.3 |' "$FR_SPEC")|$CELL_RC"
expect_eq "CELL-5 AC-11.1 each criterion of the shared cell is its own decision, its sentence naming the shared row's approach" "2" \
  "$(cell_decisions "$CELL_OUT")"

finish
