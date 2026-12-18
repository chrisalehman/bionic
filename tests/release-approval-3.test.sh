#!/bin/bash
# tests/release-approval-3.test.sh — release approval card, part 3: the findings and checks the card states, what it counts and lists in its record, and the forms its ask takes.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/release-approval.prelude.sh"

fc_states() { fc_on_log owed_answers_of "$1" "$PFC" "$RFC" | paste -sd';' -; }  # <key>
wf_card() { fc_plan "$FC_GOOD"; fc_unpage; fc_typed; }
WF_M=60000000-0000-4000-8000-0000000000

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
section "§SENTENCE: a carry holds its sentence: stated before the card, drawn on it, carried by the reply's move, refused at the card when missing"
# fails-when: the card renders over a carry with no sentence or puts its approval first; the reply drops a decision
# from the move; or the Known limits refuse after it.
FC_SA=record/wave-x/structure.md#1; FC_SB=record/wave-x/structure-whole.md#1; FC_SC=record/wave-x/adversarial-whole.md#1
fc_record structure structure piece $'finding: 1 S3 on lib/x.sh:1 a name could be clearer\nsentence: 1 a name you read is unclear'
fc_record structure-whole structure whole $'finding: 1 S3 on lib/x.sh:1 a word could be plainer\nsentence: 1 a word you read is hard'
fc_aw $'finding: 1 S2 on lib/x.sh:1 a path could break\nshown: 1 cat lib/x.sh\nsentence: 1 a path you use could break'
fc_plan "$FC_GOOD
$(fc_deferred "$FC_SA" "$FC_SB")"
fc_said() { poke "$RFC" finding-move "$1" stated "The sentence of ${1##*/}."; printf '%s' "$RC"; }
fc_snum() { fc_table | /usr/bin/grep -F "|key=finding:$FC_SC|" | sed -n 's/^release-approval\/v1|dec=\([0-9]*\)|.*/\1/p'; }
fc_page
expect_eq "SENT-1 a carry with no sentence: the card refuses (exit 1), naming the finding and the verb that states it" "1|yes|yes" \
  "$FC_RC|$(fc_has "$FC_ERR" "REFUSED — $FC_SA is carried with no Known-limits sentence")|$(fc_has "$FC_ERR" "run: bash $BIONIC_HOOKS_DIR/session-poker.sh finding-move $FC_SA stated")"
expect_eq "SENT-1b …before the approval: no page is recorded and the release approval is not opened" "|" "$(fc_pages)|$(fc_owed | /usr/bin/grep -x approve:release)"
FC_SN="$(fc_said "$FC_SA")$(fc_said "$FC_SB")"
fc_page; FC_SNN="$(fc_snum)"; FC_SNR="${FC_SNN:-0} carry, rest default"; fc_typed "$FC_SNR"
expect_eq "SENT-2 each deferral states its sentence (exit 0), standing deferred still; the card renders (exit 0), records its page and opens the approval" \
  "00|2|0|release-approval-$FC_H8.md|approve:release" "$FC_SN|$(bash "$FC_READER" "$PFC" findings | gc 'to=deferred')|$FC_RC|$(fc_pages)|$(fc_owed | /usr/bin/grep -x approve:release)"
expect_eq "SENT-2b …drawing each carried finding under Findings in its sentence, and no count line in place of them" "yes|yes|0" \
  "$(fc_has "$(fc_carried)" "The sentence of structure.md#1.")|$(fc_has "$(fc_carried)" "The sentence of structure-whole.md#1.")|$(fc_under Findings | gc 'carried as known limit')"
fc_reply
expect_eq "SENT-3 the reply that carries the open S2, which states none, refuses (exit 1) naming it, and writes no approval" "1|yes|" \
  "$RC|$(fc_has "$OUT" "the reply carries $FC_SC (decision $FC_SNN), which states no Known-limits sentence")|$(fc_appr release)"
FC_SN="$(fc_said "$FC_SC")"; fc_page
expect_eq "SENT-4 stated, the decision's carry answer draws the sentence it carries, and its replay line holds it" "0|yes|yes" \
  "$FC_SN|$(fc_has "$(fc_answers "$(fc_decision 'a path you use could break')" | /usr/bin/grep '^carry')" "it ships as a known limit of this release, which reads: The sentence of adversarial-whole.md#1.")|$(fc_has "$(fc_table)" "|key=finding:$FC_SC|default=finding-move $FC_SC fix|other=finding-move $FC_SC defer|pick=default|choices=fix/carry|why=the release approval card: fixed|stated=The sentence of adversarial-whole.md#1.")"
fc_reply
expect_eq "SENT-5 the one reply replays (exit 0): the approval written, the carry's move stating its sentence" "0|1|1" \
  "$RC|$(fc_nrel)|$(gc "^run/v1|ev=finding|ref=$FC_SC|to=defer|.*|words=$FC_SNR|.*|stated=The sentence of adversarial-whole.md#1.|" "$FC_LOG")"
fc_changelog
poke "$RFC" known-limits-part T3
expect_eq "SENT-6 with no move after the reply, the Known limits render (exit 0), the three sentences in the order their readings were registered" "0|- The sentence of structure.md#1.|- The sentence of adversarial-whole.md#1.|- The sentence of structure-whole.md#1." \
  "$RC|$(git -C "$RFC" show HEAD:CHANGELOG.md | /usr/bin/grep '^- The sentence' | paste -sd'|' -)"
poke "$RFC" finding-move "$FC_SA" defer 'carry it | the cache waits'; FC_S6A="$RC"
fc_typed "$(bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_PLAN="$3" owed_answers_of "$(finding_owed_key "$4")"' _ "$FC_LIB" "$RFC" "$PFC" "$FC_SA" 2>/dev/null | /usr/bin/grep 'defer$')"
poke "$RFC" finding-move "$FC_SA" defer 'carry it | the cache waits'
expect_eq "SENT-6b a move asks first (exit 0); on the answer, its why holding a bar is written (exit 0), its bar as ¦" "0|0|1" "$FC_S6A|$RC|$(gc "|ref=$FC_SA|to=defer|.*|why=carry it ¦ the cache waits|" "$FC_LOG")"
fc_reset
fc_record structure structure piece; fc_record structure-whole structure whole; fc_aw
fc_retype; fc_unpage
# fails-when: the card falls back to the reviewer's title, or prints the title of a finding that states no sentence.
FC_SAID='A failed write is reported as saved, so your change is lost'
fc_aw $'finding: 1 S2 on lib/x.sh:1 x_write at lib/x.sh:1 skips the rc of mv\nshown: 1 cat lib/x.sh\nsentence: 1 '"$FC_SAID."
fc_plan "$FC_GOOD"; fc_page
FC_SDEC="$(fc_sdec)"
expect_eq "SENT-7 AC-15.3 the finding for your decision prints the reviewer's sentence, with no file and line" "0|yes|0" \
  "$FC_RC|$(fc_has "$FC_SDEC" "$FC_SAID (decision")|$(printf '%s\n' "$FC_SDEC" | gc -E '[a-z./-]+\.(sh|md):[0-9]+')"
expect_eq "SENT-7b AC-10.2 …a finding that states no sentence is counted on one line and listed in the record by its title, and no line on the card says it states no sentence or prints that title" \
  "1|yes|0|" \
  "$(fc_count "1 finding with no sentence")|$(fc_has "$(fc_facts finding-unstated)" "a message could be clearer · record/wave-x/adversarial.md#1")|$(fc_out gc 'states no sentence')|$(fc_has "$FC_OUT" "a message could be clearer")"
fc_aw

section "§STATED: a carried finding is drawn on the release card in its stated sentence, word for word, and a sentence no page would show is refused when stated (AC-15.1)"
# fails-when: the card draws a carried finding as a count, or its sentence cut or reworded; a sentence stated for a note or
# an open S1, which no page draws, is written.
ST_SAID='A page cached before an edit is shown again, so you read words: the old ones.'
ST_ID=record/wave-x/structure.md#1
fc_record structure structure piece $'finding: 1 S3 on lib/x.sh:1 a cache keeps a page\nsentence: 1 a cached page is shown'
fc_aw $'finding: 1 S1 on lib/x.sh:1 a write is lost\nshown: 1 cat lib/x.sh\nsentence: 1 a write you make is lost'
fc_plan "$FC_GOOD
$(fc_deferred "$ST_ID")"
st_stated() { gc '|ev=finding|.*|stated=' "$FC_LOG"; }  # -> the sentences the run's log holds
poke "$RFC" finding-move "$ST_ID" stated "$ST_SAID"; ST_RC="$RC"
fc_page --preview
expect_eq "STATED-1 the carried finding's sentence is stated (exit 0) and written; the card (exit 0) draws it under Findings word for word, and no count of carried findings" \
  "0|1|0|1|0" "$ST_RC|$(st_stated)|$FC_RC|$(fc_carried | gc -xF "  S3   $ST_SAID")|$(fc_under Findings | gc 'carried as known limit')"
poke "$RFC" finding-move "$FC_FID" stated 'A note no page shows.'; ST_RN="$RC"; ST_ON="$OUT"
poke "$RFC" finding-move record/wave-x/adversarial-whole.md#1 stated 'An S1 no release carries.'; ST_R1="$RC"; ST_O1="$OUT"
expect_eq "STATED-2 a sentence for a note, and one for an open S1, is refused (exit 1 each) naming the finding and that no page shows it; the log still holds the one sentence" \
  "1|yes|yes|1|yes|yes|1" \
  "$ST_RN|$(fc_has "$ST_ON" "REFUSED — $FC_FID ")|$(fc_has "$ST_ON" 'no page shows')|$ST_R1|$(fc_has "$ST_O1" 'REFUSED — record/wave-x/adversarial-whole.md#1 ')|$(fc_has "$ST_O1" 'no page shows')|$(st_stated)"
fc_record structure structure piece; fc_aw; fc_unpage

section "§OWED-CHECKS: the card states each check owed before it, the whole-range release check, each planned whole run and each declared name, as run with its result and head, or not run"
# fails-when: rr_facts drops the fact, so the card says nothing of a check that is owed; or a run behind the head counts.
oc_rows() {  # <page> -> the page with the integrate row declaring copies and a planned whole run T4
  fc_inplace "$1" awk '/^\| T3 \| 8 \|/ { sub(/merge into main/, "merge into main · before-card: copies"); print
    print "| T4 | 5 | test | the whole run | T1 | 30 | REQ-1 | — | — |"; next } { print }'
}
oc_run() { printf 'run/v1|ev=run|log=.bionic/tmp/runs/%s.log|head=%s|dirty=0|rc=%s|sha256=0|starter=orchestrator%s|at=2026-10-12T14:30:00Z\n' "$@"; }  # <name> <head> <rc> [|<field>=<value>]
cp "$RFC/.bionic/config.yaml" "$TMPROOT/oc-cfg" 2>/dev/null; printf 'release-check: bash tests/a.test.sh\n' >> "$RFC/.bionic/config.yaml"
printf 'head=%s rc=0\nbase=%s (base-sha)\n' "$FC_R" "$FC_B" > "$FC_REC/release-check-oc.log"
OC_L="release check over ${FC_B:0:8}..$FC_H8"
fc_plan "$FC_GOOD
$(oc_run main-copies "$FC_C" 0 "|card=copies")" "" oc_rows; fc_page --preview; OC_T="$(fc_tests)"
expect_eq "OC-1 no run at the head: the release check, the planned whole run and the declared name each read not run, a run behind the head not counted" \
  "yes|yes|yes|" "$(fc_has "$OC_T" "$OC_L — not run")|$(fc_has "$OC_T" "T4, a planned whole run — not run")|$(fc_has "$OC_T" "copies — not run")|$(fc_has "$OC_T" "copies — ran")"
fc_plan "$FC_GOOD
$(fc_line check "$FC_R" 2026-10-12T14:20:00Z record/wave-x/release-check-oc.log)
$(oc_run main-copies-2 "$FC_R" 0 "|card=copies")
$(oc_run main-a.test.sh "$FC_R" 1 '|answers=T4')" "" oc_rows; fc_page --preview; OC_T="$(fc_tests)"
expect_eq "OC-2 each run at the head: read as run with its result and head" "yes|yes|yes" \
  "$(fc_has "$OC_T" "✅ $OC_L — ran rc=0 at $FC_H8")|$(fc_has "$OC_T" "✖️ T4, a planned whole run — ran rc=1 at $FC_H8")|$(fc_has "$OC_T" "✅ copies — ran rc=0 at $FC_H8")"
oc_shape() { bash -c '. "$1/roots.sh"; bionic_need plan-read.sh plan_shape_faults; plan_shape_faults "$2"; echo "rc=$?"' _ "$FC_LIB" "$PFC" 2>/dev/null | paste -sd'|' -; }
OC_S="$(oc_shape)"; sed -i.bak 's/^| T4 | 5 | test |/| T4 | 5 | tset |/' "$PFC"
expect_eq "OC-3 the write hook's shape check admits the mark, and reads a planted fault in the same row" "rc=1|yes" "$OC_S|$(fc_has "$(oc_shape)" 'kind tset is not one of')"
mv "$TMPROOT/oc-cfg" "$RFC/.bionic/config.yaml" 2>/dev/null || rm -f "$RFC/.bionic/config.yaml"
fc_unpage "$FC_REC/release-check-oc.log" "$PFC.bak"
oc_back_rows() {
  fc_inplace "$1" awk '/^\| T3 \| 8 \|/ { print; print "| T7 | 5 | test | the whole run | T1 | 30 | REQ-1 | — | — |"
    print "| T8 | 4 | test | the point · point | T1 | 30 | REQ-1 | — | — |"; print "| T9 | 4 | test | the point · point | T1 | 30 | REQ-1 | — | — |"; next } { print }'
}
OC_L1="$(s57_commit "$RFC" lib/x.sh 'a landing after the run')"
OC_L2="$(s57_commit "$RFC" lib/x.sh 'a second landing after the run')"
OC_SIDE="$(git -C "$RFC" commit-tree -p "$FC_B" -m 'a commit on a side branch' "$FC_B^{tree}")"
oc_line() { fc_under Tests | sed 's/^ *//' | /usr/bin/grep -Fx -- "$1" || true; }
oc_ans() { printf '%s %s — answered by the whole run at %s, rc=%s' "$@"; }
fc_plan "$FC_GOOD
$(oc_run main-whole "$FC_R" 0 '|answers=T7,T8,T9')" "" oc_back_rows; fc_page --preview
expect_eq "OC-4 a whole run two landings behind the head, answering T7, T8 and T9: each reads answered by it at its head, none reads not run" \
  "$(oc_ans ✅ 'T7, a planned whole run' "$FC_H8" 0)|$(oc_ans ✅ 'T8, a planned point run' "$FC_H8" 0)|$(oc_ans ✅ 'T9, a planned point run' "$FC_H8" 0)|" \
  "$(oc_line "$(oc_ans ✅ 'T7, a planned whole run' "$FC_H8" 0)")|$(oc_line "$(oc_ans ✅ 'T8, a planned point run' "$FC_H8" 0)")|$(oc_line "$(oc_ans ✅ 'T9, a planned point run' "$FC_H8" 0)")|$(fc_under Tests | /usr/bin/grep 'planned.* — not run')"
fc_plan "$FC_GOOD
$(oc_run main-whole "$FC_R" 1 '|answers=T7')
$(oc_run main-side "$OC_SIDE" 0 '|answers=T8')" "" oc_back_rows; fc_page --preview
expect_eq "OC-5 a run on a side branch outside the head's history answers nothing, beside one inside it that answers and reads its failure" \
  "$(oc_ans ✖️ 'T7, a planned whole run' "$FC_H8" 1)|❔ T8, a planned point run — not run|❔ T9, a planned point run — not run" \
  "$(oc_line "$(oc_ans ✖️ 'T7, a planned whole run' "$FC_H8" 1)")|$(oc_line '❔ T8, a planned point run — not run')|$(oc_line '❔ T9, a planned point run — not run')"
fc_reset

section "§WAIVER-WORDS: a refuted criterion's waiver is the sentence stated for the finding that refutes it, the card is refused while there is none, and a limit the person carried is not put again (AC-16.1, AC-16.2)"
# fails-when: the waiver prints the test row's words, the criterion's name or not run; the card renders with no
# sentence; the person's carry writes no waiver, so the criterion is put again.
WW_ID=record/wave-x/evidence.md#1
WW_SAID="If you open two pages at once, the second shows the first page's words."
fc_record evidence evidence piece $'finding: 1 S2 on lib/x.sh:1 the cache key leaves out the page\nshown: 1 cat lib/x.sh\nrefutes: 1 AC-1.2'
fc_plan "$FC_GOOD
$(fc_line review "$FC_R" 2026-10-12T14:10:00Z record/wave-x/evidence.md evidence w-read fail piece)" "" fc_owed_now; fc_page
expect_eq "WW-1 no sentence stated: the card refuses (exit 1), naming the review and the command that states the sentence, and records no page" \
  "1|yes|yes|" "$FC_RC|$(fc_has "$FC_ERR" 'REFUSED — the evidence review fails')|$(fc_has "$FC_ERR" "run: bash $BIONIC_HOOKS_DIR/session-poker.sh finding-move $WW_ID stated")|$(fc_pages)"
poke "$RFC" finding-move "$WW_ID" stated "$WW_SAID"; WW_RC="$RC"; fc_page
WW_T="$(fc_table | /usr/bin/grep -F '|key=row:AC-1.2|')"; WW_D="$(fc_decision "$WW_SAID")"
expect_eq "WW-2 stated (exit 0), the card renders (exit 0): the waiver's decision reads the sentence, refuted by the auditor, carries the finding, and is the finding's one decision" \
  "0|0|yes|yes|yes|" "$WW_RC|$FC_RC|$(fc_has "${WW_D%%$'\n'*}" "$WW_SAID")|$(fc_has "$WW_T" '|why=refuted by the auditor')|$(fc_has "$WW_T" "|default=finding-move $WW_ID defer|")|$(fc_has "$WW_T" 'not run on this release')$(fc_keys | /usr/bin/grep -xF "finding:$WW_ID")"
expect_eq "WW-3 …its heading names no criterion and no file" "0" "$(printf '%s\n' "${WW_D%%$'\n'*}" | gc -E 'AC-[0-9]|[a-z]+\.(sh|md)')"
poke "$RFC" finding-move "$WW_ID" defer 'the person carries it'
fc_typed "$(bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_PLAN="$3" owed_answers_of "$(finding_owed_key "$4")"' _ "$FC_LIB" "$RFC" "$PFC" "$WW_ID" 2>/dev/null | /usr/bin/grep 'defer$')"
poke "$RFC" finding-move "$WW_ID" defer 'the person carries it'; WW_RC="$RC"; fc_page
expect_eq "WW-4 the person's carry (exit 0) writes the criterion's waiver; the card (exit 0) lists the limit carried and waived, and puts neither again, by number or as an open ask" \
  "0|1|0|1|yes|0" "$WW_RC|$(gc '|ev=waiver|ac=AC-1.2|' "$FC_LOG")|$FC_RC|$(fc_carried | gc -xF "  S2   $WW_SAID")|$(fc_has "$FC_OUT" '1 waived by you')|$(fc_keys | /usr/bin/grep -e 'row:AC-1.2' -e "finding:$WW_ID")$(fc_out gc -F 'AC-1.2')"
fc_record evidence evidence piece; fc_retype; fc_unpage

section "§RUNS: the scorecard counts the whole runs from their run lines, and the narrow minutes from the room events"
# fails-when: whole runs counted from their proofs alone, so a stopped run or its booked copy is missed; or the narrow
# minutes counted only while a row is ready.
rr_run() { printf 'run/v1|ev=run|log=%s|head=%s|dirty=0|rc=%s|sha256=0|starter=orchestrator|%sat=2026-10-12T10:%s:00Z\n' "$@"; }  # <log> <head> <rc> <answer fields and a bar, or nothing> <minute>
rr_rows() {  # <page> -> the page holding the planned whole runs: T5 a point, T9 the regression row
  fc_after_t2 "$1" '| T5 | 4 | test | the point · point | T1 | 30 | REQ-1 | — | — |\n| T9 | 5 | test | the whole run | T5 | 30 | REQ-1 | — | — |'
}
RR_W=record/wave-x
RR_EVS="$FC_GOOD
$(rr_run $RR_W/point-run-T5-b.log "$FC_B" 0 'answers=T5|' 15)
$(rr_run $RR_W/regression-run-T9.log "$FC_C" 0 'answers=T9|' 20)
$(rr_run $RR_W/regression-run-u.log "$FC_C" 0 'answers=unplanned|unplanned=1/1|reason=a shared file changed|' 30)
$(fc_line point "$FC_B" 2026-10-12T10:16:00Z $RR_W/point-run-T5-b.log)
$(fc_line regression "$FC_C" 2026-10-12T10:21:00Z $RR_W/regression-run-T9.log)
$(fc_line regression "$FC_C" 2026-10-12T10:31:00Z $RR_W/regression-run-u.log)
run/v1|ev=room|free=4|waiting=3|running=1|at=2026-10-12T11:00:00Z
run/v1|ev=room|free=0|waiting=3|running=5|at=2026-10-12T12:00:00Z"
rr_score() { fc_in "$POKER" landing-report --scorecard "$PFC" 2>/dev/null | /usr/bin/grep -E '^(whole runs|waste):'; }
rr_card() {  # <the stopped run's line> -> the scorecard's whole-runs and waste lines over the log holding it
  fc_plan "$RR_EVS
$1" "" rr_rows
  rr_score
}
RR_OUT="$(rr_card "$(rr_run $RR_W/point-run-T5-a.log "$FC_B" 143 'answers=T5|' 10)")"
expect_contains "RUNS-1 AC-13.1 two planned rows run, one unplanned run and one stopped, three proofs: the stopped run is without a result" \
  "whole runs: 2 planned, 1 unplanned, 1 without a result · target 2 planned, at most 1 unplanned" "$RR_OUT"
expect_contains "RUNS-2 AC-13.4 room for four, three rows waiting and one running for 60 minutes, then none free: narrow 60 min" \
  "narrow 60 min" "$RR_OUT"
expect_contains "RUNS-3 a detached run stopped before its verb wrote its line is read from its booked copy, without a result" \
  "whole runs: 2 planned, 1 unplanned, 1 without a result" "$(rr_card "$(rr_run ".bionic/tmp/runs/point-T5_${FC_B:0:8}-run.sh.log" "$FC_B" 143 '' 10)")"
fc_plan "$RR_EVS" "" rr_rows
RR_U="whole|n=9|run/v1|ev=run|log=$RR_W/point-run-T5-b.log|answers=unplanned|at=2026-10-12T10:50:00Z"
RR_PL="$(rp_plant lists "$RR_U" "$RR_U")"; RR_PS="$(rp_plant state 'sum|of=room|n=2|s=0|t=36000|last=1|on=1|w=')"
expect_eq "RUNS-4 an unplanned run doubled in a leftover of the lists beside the copy and ten hours of room in a leftover state change neither scorecard line" \
  "2|1|whole runs: 2 planned, 1 unplanned, 0 without a result · target 2 planned, at most 1 unplanned|yes" \
  "$(gc '^whole|.*answers=unplanned' "$RR_PL" 2>/dev/null)|$(gc '^sum|of=room|.*t=36000' "$RR_PS" 2>/dev/null)|$(rr_score | tee "$TMPROOT/rr4" | /usr/bin/grep '^whole runs:')|$(fc_has "$(cat "$TMPROOT/rr4")" 'narrow 60 min')"

section "§OVERRUNS: the card lists each overrun line of the run's log with its budget, number and row"
# fails-when: the card reads overruns from the plan's text instead of the run's log, so one the log holds is absent,
# or lists an overrun with its budget, number or row missing.
OV_EVS="$FC_GOOD
run/v1|ev=overrun|budget=runs|n=7|amount=5|row=T4|at=2026-10-12T10:40:00Z
run/v1|ev=overrun|budget=tests|n=31|amount=30|row=-|at=2026-10-12T10:41:00Z"
fc_good; OV_NONE="$(fc_tests)"
fc_plan "$OV_EVS"; fc_page; OV_T="$(fc_tests)"
expect_eq "OV-0 precondition: the card renders (exit 0) and its Tests block holds a line" "0|yes" "$FC_RC|$(fc_has "$OV_T" 'whole suite: ')"
expect_eq "OV-1 a log with no overrun line: the card counts none" "" "$(fc_has "$OV_NONE" 'overrun')"
expect_eq "OV-2 AC-9.1 two overrun lines in the log: one line counts them, and the record lists each with its budget, number over the declared amount, and row" \
  "yes|yes|yes|" \
  "$(fc_has "$OV_T" '2 allowance overruns — record/wave-x/release-facts.md')|$(fc_has "$(fc_facts overrun)" 'runs 7/5, row T4')|$(fc_has "$(fc_facts overrun)" 'tests 31/30, no row')|$(fc_has "$OV_T" 'runs 7/5')"

section "§COUNTS: the record lists each kind of hand act with its count and the list's path, the card prints none of them, and the three counts of hand acts are one"
# fails-when: one fact per act; a line per kind of act or the raw hand-holds line on the card; the so-far line counts
# the late checks, so the three counts differ; or no list is written.
fc_plan "$CN_EVS"; rm -f "$FC_REC/hand-acts.md"; fc_page; CN_OUT="$FC_OUT"
CN_HAND="$(fc_facts handcount)"
expect_eq "CN-0 precondition: the card renders and its record lists a kind of hand act" "0|yes" "$FC_RC|$(fc_has "$CN_HAND" 'amend · ')"
expect_eq "CN-1 AC-15.2 AC-9.2 164 amends and 29 bypasses: one entry per kind, each with its count and the list's path, and no hand line or hand-holds line on the card" \
  "2|yes|yes|0|0" \
  "$(printf '%s\n' "$CN_HAND" | gc .)|$(fc_has "$CN_HAND" 'amend · 164 · record/wave-x/hand-acts.md')|$(fc_has "$CN_HAND" 'bypass · 29 · record/wave-x/hand-acts.md')|$(printf '%s\n' "$CN_OUT" | gc 'by hand: ')|$(printf '%s\n' "$CN_OUT" | gc '^hand-holds:')"
expect_eq "CN-2 …and no line above the Tests block holds a suite list or a suite's name, where the so-far line is drawn" "yes|0" \
  "$(fc_has "$(printf '%s\n' "$CN_OUT" | sed '/^Tests$/q')" 'run.so-far: ')|$(printf '%s\n' "$CN_OUT" | sed '/^Tests$/q' | gc -e 'suites=' -e '\.test\.sh')"
CN_SF="$(printf '%s\n' "$CN_OUT" | sed -n 's/.*run\.so-far: \([0-9][0-9]*\) act.*/\1/p')"
CN_ACTS="$(fc_facts handholds | sed -n 's/.*hand-holds: .* · acts=\([0-9][0-9]*\) · .*/\1/p')"
CN_SUM="$(printf '%s\n' "$CN_HAND" | awk -F' · ' '$2 ~ /^[0-9]+$/ { s += $2; n++ } END { if (n) print s }')"
expect_eq "CN-3 AC-15.2 with three late ends beside them: the so-far count, the hand-holds acts= and the per-kind sum are one number" \
  "193|193|193" "$CN_SF|$CN_ACTS|$CN_SUM"
expect_eq "CN-4 the acting draw wrote hand-acts.md, one line per act with its kind, time, what it was done to and why" "193|yes|yes" \
  "$(gc '^- ' "$FC_REC/hand-acts.md" 2>/dev/null)|$(fc_has "$(cat "$FC_REC/hand-acts.md" 2>/dev/null)" '- bypass · 2026-10-12T14:02:44Z · landed T164 by hand · the line was down')|$(fc_has "$(cat "$FC_REC/hand-acts.md" 2>/dev/null)" '- amend · 2026-10-12T14:00:00Z · w-0 · widen the files')"
CN_P="$(rp_plant lists 'hand|what=intruder|act=planted|why=a stored item|at=2026-10-12T16:00:00Z')"; fc_page
expect_eq "CN-5 a hand act planted in a leftover of the lists beside the copy is in no card's record, where the log's acts are" "1|yes|" \
  "$(gc '^hand|what=intruder' "$CN_P" 2>/dev/null)|$(fc_has "$(fc_facts handcount)" 'amend · 164')|$(fc_has "$FC_OUT$(cat "$FC_FACTS" 2>/dev/null)" 'intruder')"
rm -f "$FC_REC/hand-acts.md"

section "§OWN-ROWS: a row added by hand is a task the orchestrator added, on the card's calls and the sheet alike, and a review-born one is not"
# fails-when: a hand-added row is not counted, the card's so-far line lists the rows again, the sheet's line drops them,
# or a review-born row counts.
ow_edit() {
  bash -c '. "$1/seal.sh" && _seal_place "$2" && mkdir -p "$_SEAL_HOME" && cp "$2" "${_SEAL_FILE%.seal}.approved"' _ "$FC_LIB" "$1" || return 1
  fc_inplace "$1" awk '/^\| T3 \|/ { print; for (i = 4; i <= 6; i++) printf "| T%d | 4 | build | row | — | 30 | REQ-1 | lib/x.sh | — |\n", i; next } { print }'
}
fc_plan "$FC_GOOD
run/v1|ev=born|row=T5|reason=own|at=2026-10-12T10:40:00Z
run/v1|ev=born|row=T6|reason=review S1 on|finding=$FC_FID|at=2026-10-12T10:41:00Z" "" ow_edit
fc_page; OW_CARD="$(fc_out sed -n 's/.*\(run\.so-far: .*\)/\1/p')"
OW_SHEET="$(fc_in "$POKER" sitrep "$PFC" 2>/dev/null | /usr/bin/grep '^run\.so-far: ')"
expect_eq "OW-0 precondition: the card renders and both print a so-far line" "0|yes|yes" "$FC_RC|$(fc_has "$OW_CARD" 'so-far: ')|$(fc_has "$OW_SHEET" 'so-far: ')"
expect_eq "OW-1 T4 hand-added, T5 born own, T6 born of a review: the card's calls count two tasks added, and calls.md lists T4 and T5, each at its row's size" "yes|1|1" \
  "$(fc_has "$(fc_call_lines | fc_flat)" '2 tasks added')|$(fc_calls born | gc -x 'T4, added to the plan after its approval — no reason recorded · adds 30 min')|$(fc_calls born | gc -x 'T5, born on its own call — no reason recorded · adds 30 min')"
expect_eq "OW-2 the sheet lists the two rows on its so-far line, and the card's so-far line does not" "yes|" \
  "$(fc_has "$OW_SHEET" " · 2 rows made on the orchestrator's own call: T4, T5")|$(fc_has "$OW_CARD" "own call")"
expect_eq "OW-3 T6 is counted on neither" "|0" "$(fc_has "$OW_SHEET" T6)|$(fc_calls born | gc '^T6')"

section "§SCREEN: over 70 landings, 200 hand acts in two kinds and 50 criteria all discharged, the card is at most 100 lines"
# fails-when: the Tests block draws one line per landing again, or the landings line keeps each landing's suite list.
sc_criteria() {  # <page> -> the page's matrix holding fifty criteria, each discharged by its auditor's proof
  fc_inplace "$1" awk '/^\| — \| AC-1\.2 \|/ { for (i = 2; i <= 50; i++) printf "| — | AC-1.%d | T1 | — | planted defect %d goes red | — |\n", i, i; next } { print }'
  awk 'BEGIN { for (i = 2; i <= 50; i++) printf "run/v1|ev=proof|ac=AC-1.%d|evidence=record/generic-evidence.md|auditor=CONFIRMED|at=\n", i }' >> "$FC_EV"
}
for ((i = 1; i <= 70; i++)); do fc_published "T$((100 + i))" "$(s57_commit "$RFC" lib/x.sh "T$((100 + i)): landing $i")"; done > "$FC_SEED"
fc_plan "$CN_EVS
$(awk 'BEGIN { for (i = 0; i < 7; i++) printf "run/v1|ev=hand|what=amend|name=sc-%d|by=fixture|why=one more file|at=2026-10-12T16:00:0%dZ\n", i, i }')" "" sc_criteria
rm -f "$FC_REC/hand-acts.md"; fc_page --preview; SC_OUT="$FC_OUT"
expect_eq "SC-0 precondition: 70 landings of code past the whole run, 200 acts by hand (171 amends and 29 bypasses), every criterion proved, and the card renders" \
  "70|yes|yes|0" "$(bash "$FC_READER" "$PFC" head-proof 2>/dev/null | gc '^landing .* code$')|$(fc_has "$SC_OUT" 'run.so-far: 200 acts taken by hand')|$(fc_has "$(fc_under 'Bottom line' | fc_flat)" 'Every criterion is proved')|$FC_RC"
expect_eq "SC-1 AC-15.1 the card is at most 100 lines" "yes" "$(printf '%s\n' "$SC_OUT" | wc -l | awk '{ print ($1 <= 100 ? "yes" : "no, " $1 " lines") }')"
expect_eq "SC-2 …one line counts the 70 landings, and no line holds a landing's suite list" "1|0" \
  "$(printf '%s\n' "$SC_OUT" | gc '70 landings since the whole run: 70 of code$')|$(printf '%s\n' "$SC_OUT" | gc 'suites=')"
fc_reset
rm -f "$FC_SEED" "$FC_REC"/release-approval-*.md "$FC_REC/hand-acts.md"

section "§LATE-ENDS: the card counts the run's checks that ran late, a turn end's, a command's and a dispatch's, in one line, and prints none when there are none"
# fails-when: a line per late check, none, or only the turn ends counted; a late command or dispatch counted as an act
# by hand; or a line when there were none.
LE_EV='run/v1|ev=hand|what=%s-unjudged|deadline=7|why=ran out of time|at=2026-10-12T10:%s:00Z'
LE_EVS="$FC_GOOD
run/v1|ev=hand|what=amend|why=widen the files|at=2026-10-12T10:30:00Z
$(printf "$LE_EV\n" turn-end 41 turn-end 42 turn-end 43 command 44 dispatch 45)"
fc_plan "$FC_GOOD"; fc_page --preview; LE_NONE="$FC_RC|$(fc_out gc 'late check')"
fc_plan "$LE_EVS"; fc_page; LE_OUT="$(fc_out fc_flat)"
LE_LINES="$(fc_out gc 'late check')"
expect_eq "LE-0 precondition: the card renders and its record still counts the other hand act (amend 1)" "0|yes" "$FC_RC|$(fc_has "$(fc_facts handcount)" 'amend · 1 · record/wave-x/hand-acts.md')"
expect_eq "LE-1 five late checks in the log: one line carries the count 5 and the record's path, and no hand entry names one" "1|1|0" \
  "$LE_LINES|$(fc_count '5 late checks, left unjudged')|$(printf '%s\n%s\n' "$FC_OUT" "$(fc_facts handcount)" | gc -e '-unjudged')"
expect_eq "LE-2 a run with no late end: the card renders and prints no late-end line" "0|0" "$LE_NONE"

section "§CALLS: the orchestrator's calls are one section, one line of counts by sort and calls.md, whatever their number"
# fails-when: twenty calls take more lines than five; the section names no record, or a listed call has no reason; a
# call prints elsewhere on the card; a calls.md entry has no minutes and no none recorded, or the person's raise is not
# listed as theirs.
ca_rulings() {  # <n> -> n design calls, each with its cause and what was decided
  awk -v n="$1" 'BEGIN { for (i = 1; i <= n; i++) printf "run/v1|ev=ruling|id=d%d|recorded=%d|writer=-|cause=cause %d|belongs=lib/x.sh|adds=15|answer=pass|by=rule|text=call %d|at=2026-10-12T10:%02d:00Z\n", i, 1792000000 + i, i, i, i }'
}
fc_plan "$FC_GOOD
$(ca_rulings 5)"; fc_page; CA_5="$(fc_call_lines)"; CA_5N="$(fc_calls design | gc .)"
fc_plan "$FC_GOOD
$(ca_rulings 20)"; fc_page; CA_20="$(fc_call_lines)"; CA_20N="$(fc_calls design | gc .)"
expect_eq "CA-0 precondition: both cards draw the section, and calls.md lists 5 and 20 design calls" "0|yes|yes|5|20" \
  "$FC_RC|$(fc_has "$CA_5" "Orchestrator's calls — 5 design calls")|$(fc_has "$CA_20" "Orchestrator's calls — 20 design calls")|$CA_5N|$CA_20N"
expect_eq "CA-1 AC-12.1 twenty calls take the lines five take, and each names calls.md" \
  "$(printf '%s\n' "$CA_5" | gc .)|yes|yes" \
  "$(printf '%s\n' "$CA_20" | gc .)|$(fc_has "$(printf '%s\n' "$CA_5" | fc_flat)" '— record/wave-x/calls.md')|$(fc_has "$(printf '%s\n' "$CA_20" | fc_flat)" '— record/wave-x/calls.md')"
expect_eq "CA-2 calls.md lists each call with what was decided and its reason" "1" \
  "$(fc_calls design | gc -x 'd7: call 7 — because cause 7 · opinion pass · review unanswered · adds 15 min')"

fc_plan "$CA_EVS"; fc_page; CA_OUT="$FC_OUT"; CA_SEC="$(fc_call_lines | fc_flat)"
expect_eq "CA-3 precondition: the card draws the section" "0|yes" "$FC_RC|$(fc_has "$CA_SEC" "Orchestrator's calls — ")"
expect_eq "CA-4 AC-19.1 AC-35.1 the section counts the fourth fix, the raise and the repeat, each in its sort, the two tasks added, and the person's raise as theirs" \
  "Orchestrator's calls — 1 fourth-fix call · 1 raise of the fix cap · 1 repeated full run · 2 tasks added · 1 raise by the person — record/wave-x/calls.md" "$CA_SEC"
expect_eq "CA-5 AC-19.1 AC-35.1 calls.md lists the three with their reasons and the minutes each adds" "1|1|1" \
  "$(fc_calls fourth-fix | gc -x 'T7: split the reader — because three rows fix lib/x.sh · opinion pass · adds 20 min')|$(fc_calls raise | gc -x 'T7: fix-cap 2 to 3 — because the fourth fix is owed past the cap · adds 30 min')|$(fc_calls repeat | gc -x "at ${FC_R:0:8}: a full run again, past ${FC_C:0:8} — because code landed past the full run · adds 45 min")"
expect_eq "CA-6 AC-35.1 a task born on its own call and one born of a finding the policy leaves out are listed with their reasons and minutes, the second naming no row of the plan; a review-born one is not" "1|1|0" \
  "$(fc_calls born | gc -x 'T5, born on its own call: Read the row. — because the tick misreads a row · adds 25 min')|$(fc_calls born | gc -x 'T6, born of a finding the fix policy leaves out — because a leftover in code this run opened · adds not recorded')|$(fc_calls born | gc '^T7')"
expect_eq "CA-7 AC-35.1 the person's raise is listed in calls.md as theirs with its minutes, and leaves the record; their repeat is no call" "1|0|1|0" \
  "$(fc_calls person-raise | gc -xF 'overrun-tests 10000 to 12000 — because Pat raised it: "raise tests to 12000" · adds 10 min')|$(fc_facts raise | gc 'overrun-tests 10000 to 12000')|$(fc_facts repeat | gc 'run it once more')|$(fc_calls repeat | gc 'run it once more')"
expect_eq "CA-7b AC-35.1 every entry of calls.md ends in its minutes, or says none is recorded" "6|6" \
  "$(gc '^- ' "$FC_REC/calls.md")|$(gc -E '^- .* · adds ([0-9]+ min|not recorded)$' "$FC_REC/calls.md")"
CA_REST="$(printf '%s\n' "$CA_OUT" | awk 'f && $0 == "" { f = 0 } index($0, "Orchestrator'"'"'s calls — ") == 1 { f = 1 } !f')"
expect_eq "CA-8 AC-12.1 no other line of the card prints a call: no count of calls or raises, no row the orchestrator added (the rest of the card read: its Tests block)" \
  "yes|0|0|0|0" \
  "$(fc_has "$CA_REST" 'whole suite: ')|$(printf '%s\n' "$CA_REST" | gc 'calls the orchestrator made')|$(printf '%s\n' "$CA_REST" | gc 'raise')|$(printf '%s\n' "$CA_REST" | gc "own call")|$(printf '%s\n' "$CA_REST" | gc 'calls\.md')"
fc_good
expect_eq "CA-9 a run with no call: the section says none, and the card renders" "0|Orchestrator's calls — none" "$FC_RC|$(fc_call_lines | fc_flat)"
fc_plan "$FC_GOOD
run/v1|ev=ruling|id=dg1|row=|writer=-|question=adversarial|recorded=1792000500|cause=each writer drops its error|belongs=lib/x.sh|missed=each fix read one writer|adds=20|answer=pass|by=diagnosis|text=one error path|at=2026-10-12T10:47:00Z"
fc_page
expect_eq "CA-10 a diagnosis is counted in a sort of its own, and calls.md lists it with its question and what the last attempt missed, never as a design call" \
  "0|Orchestrator's calls — 1 diagnosis — record/wave-x/calls.md|1|0" \
  "$FC_RC|$(fc_call_lines | fc_flat)|$(fc_calls diagnosis | gc -x 'dg1, adversarial: one error path — because each writer drops its error; the last attempt missed it: each fix read one writer · opinion pass · review unanswered · adds 20 min')|$(fc_calls design | gc .)"

section "§RUN-COUNTS: release-note folds the run's counts at its instant from the calls the card draws, a waived criterion apart from the met"
# fails-when: the entry's calls are counted apart from the card's, a call or a waiver written after the instant is
# counted, a waived criterion is counted among the met, or a whole run is counted but once per log its proofs cite.
rn_counts() {  # <instant> -> the `run:` lines inside the fence release-note prints at the head and that instant
  fc_in "$POKER" release-note --at "$FC_R" --on "$1" "$PFC" 2>&1 | awk '/^```/ { f = !f; next } f && /^run: /'
}
fc_plan "$CA_EVS
run/v1|ev=waiver|ac=AC-1.2|by=Pat|said=I waive AC-1.2|at=2026-10-12T10:50:00Z
$(fc_line point "$FC_C" 2026-10-12T10:52:00Z record/wave-x/p.log)
$(fc_floor "$FC_R")"; fc_page
expect_eq "RC-0 precondition: the card counts six calls in five sorts" \
  "0|Orchestrator's calls — 1 fourth-fix call · 1 raise of the fix cap · 1 repeated full run · 2 tasks added · 1 raise by the person — record/wave-x/calls.md" \
  "$FC_RC|$(fc_call_lines | fc_flat)"
RC_ALL="$(rn_counts 2026-10-15T00:00:00Z)"
expect_eq "RC-1 AC-25.1 AC-27.1 past every fact: one line of counts, each sort the card's, the waived criterion apart from the met, the point's run and the regression's, proved twice" \
  "run: tasks=3 landed=2 planned=3 added=0 · full-runs=2 · criteria=2 met=1 waived=1 · calls=6 born=2 fourth-fix=1 person-raise=1 raise=1 repeat=1" \
  "$RC_ALL"
expect_eq "RC-2 at 10:41:30 only T1's landing and the raise are written by then: T2's landing, the later calls, the waiver and the full run are not counted" \
  "run: tasks=3 landed=1 planned=3 added=0 · full-runs=0 · criteria=2 met=1 waived=0 · calls=1 raise=1" \
  "$(rn_counts 2026-10-12T10:41:30Z)"
rc_card() { fc_out awk 'match($0, / [0-9]+ of [0-9]+ tasks landed/) { split(substr($0, RSTART + 1), a, " "); l = a[1]; t = a[3] }
  /acceptance/ && match($0, /[0-9]+ of [0-9]+ criteri(on|a) proved/) { split(substr($0, RSTART), a, " "); c = a[3]; w = 0
    if (match($0, /[0-9]+ waived by you/)) w = substr($0, RSTART, RLENGTH) + 0 }
  END { printf "landed=%s tasks=%s criteria=%s waived=%s", l, t, c, w }'; }
expect_eq "RC-3 AC-25.1 the card prints the tasks landed, the criteria and the waived the entry folds over the same run" \
  "landed=2 tasks=3 criteria=2 waived=1|landed=2 tasks=3 criteria=2 waived=1" \
  "$(rc_card)|$(printf '%s\n' "$RC_ALL" | awk '{ for (i = 1; i <= NF; i++) { split($i, k, "="); v[k[1]] = k[2] } } END { printf "landed=%s tasks=%s criteria=%s waived=%s", v["landed"], v["tasks"], v["criteria"], v["waived"] }')"

section "§AMENDMENTS: the line of calls counts each amendment of the approved plan, and calls.md lists each with the person's words and what it adopted"
# fails-when: an amendment is on no card line; calls.md omits it, its words, what it adopted or its rows' minutes, or
# quotes the recorded answer, not the words typed; a run with no amendment reads otherwise.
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
fc_plan "$AM_EVS" "" am_edit; fc_page; AM_SEC="$(fc_call_lines | fc_flat)"
expect_eq "AM-1 two amendments: the line of calls counts them, naming calls.md" "0|Orchestrator's calls — 2 plan amendments — record/wave-x/calls.md" "$FC_RC|$AM_SEC"
expect_eq "AM-2 calls.md lists each with what it adopted and the person's words, and the minutes of the rows it added, the first as typed" "1|1" \
  "$(fc_calls amend | gc -xF 'added T5; changed T1; allowances added overrun-tools — because Pat approved it: "take T5 and the tools room" · adds 40 min')|$(fc_calls amend | gc -xF 'dropped T6 — because Pat approved it: "drop T6" · adds 0 min')"
# The approved text the later sections expect.
fc_page15 > "$TMPROOT/am-page" && bash -c '. "$1/seal.sh" && _seal_place "$2" && cp "$3" "${_SEAL_FILE%.seal}.approved"' _ "$FC_LIB" "$PFC" "$TMPROOT/am-page"
fc_good
expect_eq "AM-3 a run with no amendment: the line says none, and calls.md lists none" "0|Orchestrator's calls — none|0" "$FC_RC|$(fc_call_lines | fc_flat)|$(fc_calls amend | gc .)"

section "§RULINGS: calls.md lists each design call with the opinion's answer and the review's, and one kept over an objection"
# fails-when: rr_facts lists only passed calls, counts a stamp, or reads the wrong review answer.
ru_page; RU_OUT="$(fc_out fc_flat)"
expect_eq "RU-0 precondition: the card renders (exit 0) and draws its Tests block" "0|yes" "$FC_RC|$(fc_has "$RU_OUT" 'whole suite: ')"
expect_eq "RU-1 r1, r2 kept over the objection, and r3 with no answer: an entry each, written before calls carried minutes, so none is recorded, and three design calls counted" "1|1|1|yes" \
  "$(fc_calls design | gc -x 'r1 — because c · opinion pass · review PASS · adds not recorded')|$(fc_calls design | gc -x 'r2 — because c · opinion object · kept over-objection · fallback f · review FAIL · adds not recorded')|$(fc_calls design | gc -x 'r3 — because c · opinion not asked · review unanswered · adds not recorded')|$(fc_has "$RU_OUT" "Orchestrator's calls — 3 design calls · 1 raise of the fix cap")"

section "§INSTRUCTIONS: the card counts each standing instruction with no home, and none that has one"
# fails-when: rr_facts reads no instruction lines, or names a disposed one.
ru_page
expect_eq "IN-1 I1 and I3 given and not disposed, I2 disposed: one line counts two, the record names I1 with its words, and none names I2" "1|1|0" \
  "$(fc_count '2 standing instructions with no home')|$(fc_facts instruction | gc '^I1: "keep the run moving"$')|$(fc_facts instruction | gc '^I2')"
expect_eq "IN-2 the record keeps long words whole" "yes" "$(fc_has "$(fc_facts instruction)" "I3: \"$IN_W and so on\"")"

section "§RAISES: an allowance the approved plan states is raised on the person's reply to its ask, the number in it, and every reader of it reads the raise"
# fails-when: a raise is absent from the card; budget-rule, the code room or the fix cap read the text past a raise; a
# raise is written with no reply, on a number passed to the verb, for an unstated allowance, or without the person's
# words or minutes.
ra_rule() { sed 's/^release: 1\.0\.0$/&\noverrun-tests: 10000/' "$1" > "$1.n" && mv "$1.n" "$1"; }
ra_said() { gc '|ev=raise|' "$FC_LOG" || :; }
ra_lib() { ( cd "$RFC" && bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/plan-read.sh" && shift && "$@"' _ "$FC_LIB" "$@" 2>&1 ); }
ru_page
expect_eq "RA-1 a raise line written before raises named their allowance reads as the fix cap's: listed with its row among the calls, and the cap is its 3" \
  "1|3" "$(fc_calls raise | gc -x 'T9: fix-cap 2 to 3 — no reason recorded · adds not recorded')|$(ra_lib units_fix_cap "$PFC")"
fc_plan "$FC_GOOD
run/v1|ev=approval|key=size-room|by=fixture|said=room for T9: 47,000 characters|n=47000|at=2026-10-12T10:20:00Z" "" ra_rule
fc_on_log owed_approved_keep "$PFC" || echo "RA: the approved text of $PFC was not kept"
RA_BEFORE="$(cd "$RFC" && bash "$CARD" budget-rule "$PFC" tests)|$(cd "$RFC" && bash "$CARD" size-room "$PFC")|$(ra_lib units_fix_cap "$PFC")"
expect_eq "RA-2 precondition: the approved plan states overrun-tests: 10000, the person approved a room of 47,000, the cap is its rigor's default" \
  "0 10000 approved|47000 fixture|1" "$RA_BEFORE"
ra_poke() { fc_ap raise overrun-tests "$@"; }
ra_budget() { fc_on_log owed_open --answers "raise $1 to <n>" "budget:$1" "budget: $1 of T1" "$2" >/dev/null; }
ra_open() { fc_owed | gc -x "$1" || :; }
RA_AT=2030-01-01T00:00:00.000Z
ra_budget tests 'tests 9000/0 at the landing of T1, past its rule of 10000 over: nothing landed, and the person rules'
ra_budget code 'code 900/0 at the landing of T1, past its rule of 500 over: nothing landed, and the person rules'
ra_poke --adds 10
expect_eq "RA-3 no reply to the budget's ask yet: refused (exit 1), nothing appended, the ask open" "1|0|1" "$RC|$(ra_said)|$(ra_open budget:tests)"
ra_poke 12000 'raise tests to 12000' --adds 10
expect_eq "RA-3b a number or words passed to the verb: the usage error (exit 2), nothing appended" "2|0" "$RC|$(ra_said)"
fc_ap raise overrun-tools --adds 10; RA_UNSTATED="$RC|$(ra_said)"
expect_eq "RA-4 an allowance the approved plan does not state: refused (exit 1), nothing appended" "1|0" "$RA_UNSTATED"
expect_contains "RA-4b …naming the allowance" 'states no overrun-tools to raise' "$OUT"
SAID_AT="$RA_AT" said_as typed "$RFC" 'raise tests to 9000'; ra_poke --adds 10
expect_eq "RA-5 a number not above the allowance's value: not raised (exit 0) naming it, no raise appended, the ask asked again" "0|0|yes|1" \
  "$RC|$(ra_said)|$(fc_has "$OUT" '9000 is not above its value, 10000')|$(ra_open budget:tests)"
fc_ap raise fix-cap --adds 10; RA_ASK="$RC|$(ra_open raise:fix-cap)|$(fc_has "$OUT" 'Reply "raise fix-cap to <n>".')"
expect_eq "RA-5b an allowance no landing asks: the verb opens its ask, stating the slot, and appends no raise (exit 0)" "0|1|yes|0" "$RA_ASK|$(ra_said)"
# fails-when: the raise reads the first digits, so T9 is the number.
SAID_AT="$RA_AT" said_as typed "$RFC" 'Give T9 one more fix: fix-cap 4'; fc_ap raise fix-cap --adds 10
expect_eq "RA-5c a message that is not the ask's answer gives no number: refused (exit 1), nothing appended" "1|0" "$RC|$(ra_said)"
ra_poke
expect_eq "RA-5d AC-35.1 a raise naming no task and stating no minutes: the usage error (exit 2) naming them, nothing appended" "2|0|yes" \
  "$RC|$(ra_said)|$(fc_has "$OUT" "--adds <the minutes it adds>")"
fc_ap raise size-room --adds 10
fc_page --preview; RA_ASKED="$(fc_decisions | fc_flat)"
SAID_AT="$RA_AT" said_as typed "$RFC" 'raise tests to 12000' 'raise size-room to 50,000' 'raise fix-cap to 4'
ra_poke --adds 10; RA_RC="$RC"
fc_ap raise size-room --adds 10; RA_RC="$RA_RC|$RC"
fc_ap raise fix-cap --adds 10; RA_RC="$RA_RC|$RC"
expect_eq "RA-6 the person's words raise each of the three kinds (exit 0 each)" "0|0|0" "$RA_RC"
expect_eq "RA-7 AC-10.1 budget-rule tests prints 12000 approved+raise, the code room 50000 and the fix cap 4: each reader reads the raise" \
  "0 12000 raised|50000 $GIT_AUTHOR_NAME|4" "$(cd "$RFC" && bash "$CARD" budget-rule "$PFC" tests)|$(cd "$RFC" && bash "$CARD" size-room "$PFC")|$(ra_lib units_fix_cap "$PFC")"
expect_eq "RA-8 AC-9.2 the raise names the person beside the words they typed, and the allowance before and after" "1" \
  "$(gc "|ev=raise|allowance=overrun-tests|from=10000|to=12000|by=$GIT_AUTHOR_NAME|said=raise tests to 12000|adds=10|at=" "$FC_LOG")"
RA_N="$(ra_said)"; RA_W="$(ra_lib allowance_raise "$PFC" overrun-tests 12000 13000 10 "$GIT_AUTHOR_NAME" '' >/dev/null; echo $?)"
expect_eq "RA-9 AC-9.2 the one writer refuses a raise naming the person with no words (exit 2), nothing appended" "3|2|3" "$RA_N|$RA_W|$(ra_said)"
RA_W="$(ra_lib allowance_raise "$PFC" overrun-tests 12000 13000 '' orchestrator '' >/dev/null; echo $?)"
expect_eq "RA-9b AC-35.1 the one writer refuses a raise with no number of minutes (exit 2), nothing appended" "2|3" "$RA_W|$(ra_said)"
fc_page; RA_OUT="$(fc_out fc_flat)"
expect_eq "RA-10 AC-10.1 AC-35.1 the person's raise is theirs: calls.md lists it with its allowance, its value before and after, the words and its minutes, and the card draws no line of it" "0|yes|0" \
  "$FC_RC|$(fc_has "$(fc_calls person-raise)" "overrun-tests 10000 to 12000 — because $GIT_AUTHOR_NAME raised it: \"raise tests to 12000\" · adds 10 min")|$(fc_out gc '10000 to 12000')"
expect_eq "RA-11 AC-8.2 before the raise both budgets' asks are the person's decisions; after it, the tests budget's is closed and not listed, the code budget's still is" \
  "yes|yes|0|yes|1" \
  "$(fc_has "$RA_ASKED" 'Not by reply: tests 9000/0')|$(fc_has "$RA_ASKED" 'Not by reply: code 900/0')|$(fc_decisions | gc 'tests 9000/0')|$(fc_has "$(fc_decisions | fc_flat)" 'Not by reply: code 900/0')|$(ra_open budget:code)"
fc_on_log owed_open --answers "raise tests to 15000;raise tests to <n>" --proposes budget:tests "budget: tests of T1" "raise tests to 15000 lets T1 in" >/dev/null
SAID_AT=2030-01-01T00:10:00.000Z said_as typed "$RFC" 'Yes.'; ra_poke --adds 5
expect_eq "RA-12 a budget's ask that proposes a number: yes raises it to that number (exit 0), recording the answer proposed, and closes the ask" \
  "0|1|0" "$RC|$(gc "|ev=raise|allowance=overrun-tests|from=12000|to=15000|by=$GIT_AUTHOR_NAME|said=raise tests to 15000|adds=5|at=" "$FC_LOG")|$(ra_open budget:tests)"
rm -f "$(fc_on_log owed_approved "$PFC")"

section "§STANDING-USES: the card counts the standing approvals and their uses, the record lists each with one line per use and its date, and none when the log holds none"
# fails-when: the standing approvals or their uses do not reach the card, or it draws one for a log with none.
SU_EVS="$FC_GOOD
run/v1|ev=approval|key=standing.1|by=$GIT_AUTHOR_NAME|scope=approval:deploy-web|covers=deploy-web:T3:1.1|said=deploys are yours|at=2026-10-12T10:30:00Z
run/v1|ev=approval|key=deploy-web|by=standing.1|said=deploys are yours|at=2026-10-13T10:31:00Z"
fc_good; SU_NONE="$FC_RC|$(fc_out gc 'standing approval')|$(fc_facts standing | gc .)"
fc_plan "$SU_EVS"; fc_page; SU_OUT="$(fc_out fc_flat)"
expect_eq "SU-0 precondition: the card renders (exit 0) and its Tests block holds a line" "0|yes" "$FC_RC|$(fc_has "$(fc_tests)" 'whole suite: ')"
expect_eq "SU-1 a standing approval and one use: one count line, the record listing the approval with its words, then the use with its date" "1|yes|yes" \
  "$(fc_count '2 standing approvals and uses')|$(fc_has "$(fc_facts standing)" 'standing: standing.1 approval:deploy-web — deploys are yours')|$(fc_has "$(fc_facts standing)" 'standing.1 covered deploy-web · 2026-10-13')"
expect_eq "SU-2 a log with no standing approval: the card renders and neither it nor its record names one" "0|0|0" "$SU_NONE"

section "§STANDING-RED: a standing red is named by the tick, the sitrep and the card, each with its suite and head, until its suite next runs green"
# fails-when: one of the three omits an open standing red, the card's fact is not emitted, or one still names it after
# a later green verdict of its suite.
SD_WORDS="its failing lines fail at the accepted head too"
SD_LINE="standing red a.test.sh at ${FC_C:0:8}: $SD_WORDS"
SD_STAND="run/v1|ev=standing|head=$FC_C|suite=a.test.sh|lines=1|log=/fixture/standing-a.log|cause=code|against=-|at=2026-10-12T14:00:00Z"
SD_PUB="run/v1|ev=published|row=T6|commit=$FC_F6|kind=queue|by=w-T6|why=landed|at=2026-10-12T14:10:00Z"
sd_card() { fc_page --preview; fc_tests; }  # -> the card's Tests block
sd_sitrep() { fc_in "$POKER" sitrep "$PFC" 2>/dev/null; }
sd_names() {  # <text> -> yes when the text holds the line
  case "$(printf '%s\n' "$1" | fc_flat)" in *"$SD_LINE"*) echo yes ;; esac
}
fc_plan "$FC_GOOD
$SD_STAND
$SD_PUB" "" fc_t6_row
SD_CARD="$(sd_card)"; SD_SR="$(sd_sitrep)"; SD_TICK="$(sd_tick)"
expect_eq "sd0 precondition: the card renders its Tests block, the sitrep prints its suites line and the tick prints its sitrep line (the extractors read real output)" "yes|yes|yes" \
  "$(fc_has "$SD_CARD" 'whole suite: ')|$(fc_has "$SD_SR" 'tests.suites-run: ')|$(fc_has "$SD_TICK" 'poker: sitrep ')"
expect_eq "sd1 the tick, the sitrep and the card each print standing red a.test.sh at ${FC_C:0:8}" "yes|yes|yes" "$(sd_names "$SD_TICK")|$(sd_names "$SD_SR")|$(sd_names "$SD_CARD")"
SD_MUT="$TMPROOT/sd-mut"
fc_copy "$SD_MUT"
sed '/standing-red/d' "$BIONIC_HOOKS_DIR/poker/plan.sh" > "$SD_MUT/hooks/poker/plan.sh"
expect_eq "sd1m-pre the plant changed the copy's plan.sh (it emits the fact today)" "1" \
  "$(cmp -s "$BIONIC_HOOKS_DIR/poker/plan.sh" "$SD_MUT/hooks/poker/plan.sh" && echo 0 || echo 1)"
SD_MCARD="$( ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$SD_MUT/hooks/session-poker.sh" release-approval --preview "$PFC" 2>/dev/null ) \
  | awk 'f && $0 == "" { exit } f { print } $0 == "Tests" || index($0, "Tests — ") == 1 { f = 1 }' | fc_flat)"
expect_eq "sd1m the card with its standing-red fact not emitted still renders its Tests block and names nothing of the standing red" "yes|" "$(fc_has "$SD_MCARD" 'whole suite: ')|$(sd_names "$SD_MCARD")"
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

section "§STANDING-FINDINGS: a question's newest pass is its whole reading: a defect two passes registered is listed once on the card, in the Known limits and in the PR facts"
# Pass 2 restates one of pass 1's two deferrals and drops the other.
# fails-when: a defect both passes registered prints twice on the card, the rendered Known limits or the PR facts, or the defect
# the second pass dropped prints at all.
sf_rec() {  # <name> <finding and sentence lines> <count> -> a rated adversarial pass over B..C in the readers' grammar
  printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: piece\nfindings: %s\n%s\n\nwhat the reader found\n' \
    "${FC_B:0:10}" "${FC_C:0:10}" "$3" "$2" > "$FC_REC/$1.md"
}
SF_A=record/wave-x/critic-adversarial.md; SF_B=record/wave-x/critic-adversarial-2.md
sf_rec critic-adversarial $'finding: 1 S3 on lib/x.sh:1 the cache keeps an old page\nsentence: 1 A stale cache can serve you an old page.\nfinding: 2 S3 on lib/x.sh:1 the log is never rotated\nsentence: 2 A busy log is never rotated and fills the disk.' 2
sf_rec critic-adversarial-2 $'finding: 1 S3 on lib/x.sh:1 the cache serves a page from before an edit\nsentence: 1 After an edit the cache may still show the page as it was.\nrestates: 1 record/wave-x/critic-adversarial.md#9' 1
fc_plan "$FC_GOOD"
new_roster "$RFC"
fc_crit sf-crit adversarial "$SF_A" "$SF_B"
poke "$RFC" proof-add review "$SF_A" --question adversarial --reader sf-crit; SF_R1="$RC"; SF_O1="$OUT"
poke "$RFC" proof-add review "$SF_B" --question adversarial --reader sf-crit; SF_R2="$RC"; SF_O2="$OUT"
SF_ST=""; for SF_ID in "$SF_A#1" "$SF_A#2" "$SF_B#1"; do
  SF_S="$(sed -n "s/^sentence: ${SF_ID##*#} //p" "$RFC/.bionic/docs/${SF_ID%#*}")"; poke "$RFC" finding-move "$SF_ID" stated "$SF_S"; SF_ST="$SF_ST$RC"
done
# Acknowledged, so the draw is no longer held.
printf 'sweeper-ledger/v1|event=ack|name=sf-crit|at=2026-10-12T15:00:00Z\n' >> "$(ack_ledger_of "$RFC")"
expect_eq "(sf0) precondition: both passes register (exit 0), proof-add writes each deferral, and each states its sentence (exit 0 each)" "0|0|3|000" \
  "$SF_R1|$SF_R2|$(gc '^run/v1|ev=finding|ref=record/wave-x/critic-adversarial[-2]*\.md#[12]|severity=S3|.*to=deferred' "$FC_LOG")|$SF_ST"
expect_eq "(sf0b) the second pass registers with its link to no finding reported, and the finding stands on its own" "1" "$(printf '%s\n' "$SF_O2" | gc -F "$SF_B#1 restates $SF_A#9, which names no finding")"
[ "$SF_R1$SF_R2" = 00 ] || printf '%s\n%s\n' "$SF_O1" "$SF_O2" | sed 's/^/    | /' | head -12
sf_count() {  # <poker> -> `<card>|<known-limits-part>|<pr-facts>`: the lines naming the cache defect, then the rotated-log defect, on each; the card's with its record's
  local p="${1:-$POKER}" card kl pr
  card="$( fc_in "$p" release-approval "$PFC" 2>/dev/null \
    | awk 'f && $0 == "" { exit } f { print } $0 == "Findings" || index($0, "Findings — ") == 1 { f = 1 }')"
  card="$card"$'\n'"$(for k in finding finding-fixed finding-carried finding-unlogged finding-unstated; do fc_facts "$k"; done)"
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
expect_eq "(sf1) one line per defect on the card, in known-limits-part and in the PR facts" "1|1|1~0|0|0" "$SF_N"
SF_M="$TMPROOT/sf-mut"; SF_P=payload/scripts/lib/reader.sh
# card.sh reaches session-poker.sh by payload/hooks.
fc_copy "$SF_M" && ln -s ../hooks "$SF_M/payload/hooks"
anchor file payload/scripts/lib/reader.sh '"|scope=" vf("scope")' '"|scope=" vf("evidence")' "$SF_M/$SF_P"
expect_eq "(sf1-m) the plant keys passes by record path, and under it the card, the Known limits and the PR facts each list the cache defect twice and the dropped one once" \
  "1|2|2|2~1|1|1" "$(cmp -s "$BIONIC_HOOKS_DIR/../$SF_P" "$SF_M/$SF_P" && echo 0 || echo 1)|$(sf_count "$SF_M/hooks/session-poker.sh")"
fc_reset; fc_unpage "$FC_REC"/critic-adversarial*.md "$(roster_of "$RFC")"

section "§PLAIN: a decision says in a sentence what is decided, and for each answer what follows"
# fails-when: a decision drawn as an id and a status word alone, without its row's words, its sentence or its own text;
# an answer names no consequence.
# pl_plain <decision> -> `<heading words>|<answers>|<answers of four words or more>`
pl_plain() {
  local a; a="$(fc_answers "$1")"
  printf '%s|%s|%s' "$(printf '%s\n' "$1" | awk '/^[0-9]+\. |^- Not by reply: / { h = 1 } h && !/^   - / { print } /^   - / { exit }' | fc_flat | wc -w | tr -d ' ')" \
    "$(printf '%s\n' "$a" | gc .)" "$(printf '%s\n' "$a" | awk -F': ' 'NF > 1 { $1 = ""; if (split($0, w, " ") >= 4) n++ } END { print n + 0 }')"
}
PL_SAID='A failed write is reported as saved, so your change is lost'
fc_aw $'finding: 1 S2 on lib/x.sh:1 x_write skips the rc of mv\nshown: 1 cat lib/x.sh\nsentence: 1 '"$PL_SAID."
fc_plan "$FC_GOOD" "" fc_owed_now
fc_ask budget:tests 'tests 9000/0 at the landing of T1, past its rule of 4000 over: nothing landed, and the person rules'
fc_page --preview
PL_ROW="$(fc_decision 'AC-1.2')"; PL_FIND="$(fc_decision "$PL_SAID")"; PL_ASK="$(fc_decision 'tests 9000/0 at the landing of T1')"
expect_eq "PLAIN-0 precondition: the card draws (exit 0), and the extractor finds the criterion's, the finding's and the ask's decision" "0|yes|yes|yes" \
  "$FC_RC|$([ -n "$PL_ROW" ] && echo yes)|$([ -n "$PL_FIND" ] && echo yes)|$([ -n "$PL_ASK" ] && echo yes)"
expect_eq "PLAIN-1 AC-8.1 the criterion's decision is said in its Test design row's words, what its test fails when, and each of its two answers says what follows" \
  "yes|yes|yes|2|2" "$(fc_has "$(printf '%s' "$PL_ROW" | fc_flat)" 'Its test fails when: a second planted defect.')|$(fc_answers "$PL_ROW" | /usr/bin/grep -q '^waive (recommended, default): AC-1.2 is waived on your word' && echo yes)|$(fc_answers "$PL_ROW" | /usr/bin/grep -q '^run it: AC-1.2 stays open' && echo yes)|$(pl_plain "$PL_ROW" | cut -d'|' -f2-)"
expect_eq "PLAIN-2 AC-8.1 the finding's decision is its stated sentence, and each of its two answers says what follows" \
  "yes|yes|yes|2|2" "$(fc_has "$(printf '%s' "$PL_FIND" | fc_flat)" "$PL_SAID")|$(fc_answers "$PL_FIND" | /usr/bin/grep -q '^fix now, one row (recommended, default): a row is added to fix it' && echo yes)|$(fc_answers "$PL_FIND" | /usr/bin/grep -q '^carry: it ships as a known limit' && echo yes)|$(pl_plain "$PL_FIND" | cut -d'|' -f2-)"
expect_eq "PLAIN-3 AC-8.1 the ask is drawn in its own text, not by reply, and each of its two answers says what follows" \
  "yes|yes|yes|2|2" "$(printf '%s\n' "$PL_ASK" | head -1 | /usr/bin/grep -q '^- Not by reply: tests 9000/0 at the landing of T1' && echo yes)|$(fc_answers "$PL_ASK" | /usr/bin/grep -q '^raise: reply "raise tests to <n>"; overrun-tests is raised to that number' && echo yes)|$(fc_answers "$PL_ASK" | /usr/bin/grep -q '^keep: the rule stands, and the row past it lands only once its change fits under it' && echo yes)|$(pl_plain "$PL_ASK" | cut -d'|' -f2-)"
expect_eq "PLAIN-4 AC-8.1 no decision is an id and a status word alone: each heading holds more than six words" "yes|yes|yes" \
  "$([ "$(pl_plain "$PL_ROW" | cut -d'|' -f1)" -gt 6 ] && echo yes)|$([ "$(pl_plain "$PL_FIND" | cut -d'|' -f1)" -gt 6 ] && echo yes)|$([ "$(pl_plain "$PL_ASK" | cut -d'|' -f1)" -gt 6 ] && echo yes)"
expect_eq "PLAIN-5 AC-7.1 the line under the title is the page for the person's decisions, counting the ask apart from those the reply answers" "yes" \
  "$(fc_out sed -n 2p | /usr/bin/grep -qE '^This page is for your decisions: you owe [0-9]+, [0-9]+ answered by your reply and 1 in your own words\.$' && echo yes)"
fc_aw

section "§STRUCTURE-FINDING: a structure finding carried is counted among the card's findings, and its record holds its sentence"
# An S3 on structure finding is deferred, so carried.
# fails-when: a structure reading's findings are left out of the card's count, or carried with no sentence.
SR_REL=record/wave-x/critic-structure.md
SR_SAID='Two copies of the page size can drift apart.'
printf '%s\n' "reviewed: ${FC_B:0:10}..${FC_C:0:10}" "question: structure" "result: flag" "scope: piece" \
  "check: reuse FLAG lib/x.sh:1 sizes the page again, as lib/y.sh does" "check: one-site PASS one owner each" \
  "check: first-principles PASS no cause worked around" "findings: 1" \
  "finding: 1 S3 on lib/x.sh:1 the page size is computed in two places" "sentence: 1 $SR_SAID" > "$RFC/.bionic/docs/$SR_REL"
fc_plan "$FC_GOOD"
sr_count() { fc_out sed -n 's/^Findings — \([0-9][0-9]*\)$/\1/p'; }  # the card's count of findings, empty for none
sr_carried() { fc_carried | gc .; }  # the carried findings the card draws
fc_good; SR_N0="$(sr_count)"; SR_C0="$(sr_carried)"
new_roster "$RFC"
fc_crit sr-crit structure "$SR_REL"
poke "$RFC" proof-add review "$SR_REL" --question structure --reader sr-crit; SR_RC="$RC"
printf 'sweeper-ledger/v1|event=ack|name=sr-crit|at=2026-10-12T15:00:00Z\n' >> "$(ack_ledger_of "$RFC")"
poke "$RFC" finding-move "$SR_REL#1" stated "$SR_SAID"
expect_eq "(sr0) precondition: the structure reading registers (exit 0) and writes the finding's deferral" "0|1" \
  "$SR_RC|$(gc "^run/v1|ev=finding|ref=$SR_REL#1|severity=S3|.*to=deferred" "$FC_LOG")"
[ "$SR_RC" = 0 ] || fc_show
# Drawn once the reader is acknowledged.
fc_page; SR_C1="$((SR_C0 + 1))"
expect_eq "(sr1) the card's count of findings rises by one with the structure reading, and its carried findings with it" \
  "$(( ${SR_N0:-0} + 1 ))|$SR_C1" "$(sr_count)|$(sr_carried)"
expect_eq "(sr2) …the card draws the structure finding in its sentence, which the reviewer's record holds" "1|1" \
  "$(fc_carried | gc -xF "  S3   $SR_SAID")|$(gc -xF "sentence: 1 $SR_SAID" "$RFC/.bionic/docs/$SR_REL")"
# An S2 nothing carries waits on the person.
SR_REL2=record/wave-x/critic-structure-2.md
sed -e 's/^result: flag$/result: fail/' -e 's/^check: reuse FLAG /check: reuse FAIL /' -e 's/^finding: 1 S3 /finding: 1 S2 /' -e 's/^sentence: 1 .*/shown: 1 cat lib\/x.sh\n&/' "$RFC/.bionic/docs/$SR_REL" > "$RFC/.bionic/docs/$SR_REL2"
fc_crit sr-crit2 structure "$SR_REL2"
poke "$RFC" proof-add review "$SR_REL2" --question structure --reader sr-crit2; SR_RC2="$RC"
[ "$SR_RC2" = 0 ] || fc_show
fc_page --preview
SR_DEC="$(fc_sdec)"
expect_eq "(sr3) a structure finding rated S2 registers open (exit 0), and the card draws it as a line awaiting the person's decision" \
  "0|0|1" "$SR_RC2|$(gc "^run/v1|ev=finding|ref=$SR_REL2#1|.*to=deferred" "$FC_LOG")|$(printf '%s\n' "$SR_DEC" | /usr/bin/grep -F "${SR_SAID%.}" | gc 'S2 .*(decision [0-9]')"
rm -f "$RFC/.bionic/docs/$SR_REL" "$RFC/.bionic/docs/$SR_REL2" "$FC_REC"/release-approval-*.md "$(roster_of "$RFC")"

section "§FINDING-STANDS: a finding stands from the pass that raised it until it is settled, whatever pass of its question comes after"
# fails-when: a replaced pass's open finding leaves the list or the card when a later pass registers, or a restated
# finding loses its earlier id's sentence, or keeps a fix the restating pass read.
fst_rec() {  # <name> <question> <result> <count> [<line>...] -> a pass over B..C in the readers' grammar
  local n="$1" q="$2" r="$3" c="$4"; shift 4
  { printf 'reviewed: %s..%s\nquestion: %s\nresult: %s\nscope: piece\nfindings: %s\n' "${FC_B:0:10}" "${FC_C:0:10}" "$q" "$r" "$c"
    [ $# -eq 0 ] || printf '%s\n' "$@"; printf '\nwhat the reader found\n'; } > "$FC_REC/$n.md"
}
fst_stand() { fc_lib 'proof_findings_standing "$2" "$3"'; }
fst_said() { fc_lib 's="$(proof_finding_stated "$2" "$4")"; printf "%s rc=%s" "$s" "$?"' "$1"; }
FST_A=record/wave-x/critic-structure.md; FST_B=record/wave-x/critic-structure-2.md
FST_SAID='A probe finding that no task, waiver or deferral answers.'
FST_CK=('check: one-site PASS one owner each' 'check: first-principles PASS no cause worked around')
fst_rec critic-structure structure fail 1 'check: reuse FAIL lib/x.sh:1 sizes the page again' "${FST_CK[@]}" \
  'finding: 1 S2 on lib/x.sh:1 a probe finding left open' 'shown: 1 cat lib/x.sh' "sentence: 1 $FST_SAID"
fst_rec critic-structure-2 structure pass 0 'check: reuse PASS no new site' "${FST_CK[@]}"
fc_plan "$FC_GOOD"
new_roster "$RFC"
fc_crit fst-crit structure "$FST_A" "$FST_B"
poke "$RFC" proof-add review "$FST_A" --question structure --reader fst-crit; FST_R1="$RC"; FST_O1="$(fc_owed | gc -x 'waive:structure')"
poke "$RFC" proof-add review "$FST_B" --question structure --reader fst-crit; FST_R2="$RC"
expect_eq "(fst0) precondition: the failing pass registers and opens the structure waive ask, and the clean pass registers (exit 0 each)" "0|1|0" \
  "$FST_R1|$FST_O1|$FST_R2"
[ "$FST_R1$FST_R2" = 00 ] || fc_show
expect_eq "(fst1) the open finding of the replaced pass still stands, rated to fix" "$FST_A#1 S2 on fix" \
  "$(fst_stand | /usr/bin/grep -F 'critic-structure' | awk '{ print $1, $2, $3, $4 }')"
fc_page --preview
FST_DEC="$(fc_sdec)"
expect_eq "(fst2) the card draws it awaiting the person's decision, and the structure verdict is the clean pass's" "1|✅" \
  "$(printf '%s\n' "$FST_DEC" | /usr/bin/grep -F "${FST_SAID%.}" | gc 'S2 .*(decision [0-9]')|$(cv_mark structure)"
expect_eq "(fst3) the clean pass closes the waive ask, as the judge reads the question covered; the finding stands on its own (fst1, fst2)" "0" "$(fc_owed | gc -x 'waive:structure')"
rm -f "$FC_REC"/critic-structure*.md "$FC_REC"/release-approval-*.md "$(roster_of "$RFC")"

# A restated finding keeps its earlier id's sentence and fix.
FST_C=record/wave-x/critic-adversarial.md; FST_D=record/wave-x/critic-adversarial-2.md
FST_CS='A stale cache can serve you an old page.'
fst_rec critic-adversarial adversarial fail 3 'finding: 1 S3 on lib/x.sh:1 the cache keeps an old page' "sentence: 1 $FST_CS" \
  'finding: 2 S2 on lib/x.sh:2 the writer drops its error' 'shown: 2 cat lib/x.sh' 'finding: 3 S2 on lib/x.sh:3 the lock is never freed' 'shown: 3 cat lib/x.sh'
fst_rec critic-adversarial-2 adversarial fail 3 'finding: 1 S3 on lib/x.sh:1 the cache keeps an old page' \
  'finding: 2 S2 on lib/x.sh:2 the writer loses its error' 'shown: 2 cat lib/x.sh' "restates: 2 $FST_C#2" \
  'finding: 3 S2 on lib/x.sh:3 the lock leaks' 'shown: 3 cat lib/x.sh' "restates: 3 $FST_C#3"
FC_F6="$(s57_commit "$RFC" lib/x.sh 'T6: the writer reports its error')"
fc_published T6 "$FC_F6" > "$FC_SEED"
FST_EV="$FC_GOOD
$(fc_line review "$FC_C" 2026-10-12T12:30:00Z "$FST_C" adversarial w-read flag piece)
run/v1|ev=finding|ref=$FST_C#1|severity=S3|reach=on|to=deferred|title=the cache keeps an old page|at=2026-10-12T12:31:00Z
run/v1|ev=born|row=T6|reason=review S2 on|finding=$FST_C#2|at=2026-10-12T12:45:00Z
$(fc_line review "$FC_F6" 2026-10-12T14:30:00Z "$FST_D" adversarial w-read fail piece)"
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

section "§SLOW-RECORD: the card's record lists each suite past the limit with its seconds, in the tick's sentence, until it next runs under it (AC-38.2, AC-27.1)"
# fails-when: the `slow-suite` fact is not emitted or not recorded; line_slow_open takes a discarded verdict's time, or
# keeps a suite a later run brought under the limit; or the card or tick spells the sentence itself. The limit is one
# second, as tests/slow-suite.test.sh sets it.
export BIONIC_LINE_SUITE_BAR=1
sl_v() { printf 'run/v1|ev=verdict|row=T1|commit=%s|suite=tests/%s|result=%s|log=-|actual=%s|at=2026-10-12T10:%s:00Z\n' "$FC_C" "$@"; }
sl_draw() {  # <events> -> SL_REC, the slow suites the acting draw's record lists; SL_TICK, the tick's slow lines
  fc_plan "$FC_GOOD
$1"; fc_page; SL_REC="$(fc_facts slow-suite)"
  SL_TICK="$(sd_tick | sed -n 's/^poker: \(slow .*\)/\1/p')"
}
sl_line() { printf '%s\n' "$1" | /usr/bin/grep -F "slow $2 "; }  # <lines> <suite file> -> its line
SL_EVS="$(sl_v b.test.sh green 5 31; sl_v c.test.sh green 0 32; sl_v d.test.sh green 7 33)"
sl_draw "$SL_EVS"
expect_eq "sl0 precondition: the acting draw renders (exit 0), counts two slow suites on one line and its record lists them; the tick names a slow suite" \
  "0|1|2|yes" "$FC_RC|$(fc_count '2 suites over ten minutes')|$(printf '%s\n' "$SL_REC" | gc .)|$(fc_has "$SL_TICK" 'slow ')"
expect_eq "sl1 the record names b at its 5 s and d at its 7 s, and not c, which ran under the limit" "yes|yes|" \
  "$(fc_has "$SL_REC" 'slow b.test.sh 5s at its last landing')|$(fc_has "$SL_REC" 'slow d.test.sh 7s at its last landing')|$(fc_has "$SL_REC" 'c.test.sh')"
expect_eq "sl2 the record's line for b is the tick's line for b, one sentence (the line read is non-empty)" "yes|$(sl_line "$SL_TICK" b.test.sh)" \
  "$([ -n "$(sl_line "$SL_REC" b.test.sh)" ] && echo yes)|$(sl_line "$SL_REC" b.test.sh)"
sl_draw "$SL_EVS
$(sl_v b.test.sh discarded 0 34; sl_v c.test.sh discarded 9 35; sl_v d.test.sh green 0 36)"
expect_eq "sl3 later, a discarded b and c move no time and d runs under the limit: the record still names b at 5 s, and neither c nor d" \
  "0|yes||" "$FC_RC|$(fc_has "$SL_REC" 'slow b.test.sh 5s')|$(fc_has "$SL_REC" 'c.test.sh')|$(fc_has "$SL_REC" 'd.test.sh')"
unset BIONIC_LINE_SUITE_BAR

section "§WHOLE-FORM: the card's ask states the three whole answers, and a whole answer counts only in a form it states"
# fails-when: the ask states another line; an approved typed for another ask publishes the release or is spent by the
# reply; the stated form leaves the card unanswered or its close drops the words; or the last line names a form the ask
# does not state.
fc_said() { gc -F "|message=$1" "$FC_LOG"; }  # <message id> -> how many lines of the run's log name it
WF_COPY=copy:c0ffee000001; WF_P="$FC_REC/release-approval-$FC_H8.md"
wf_card; fc_page
expect_eq "WF-0 drawn by release-approval with no other ask open, the card's ask states the three whole answers, and its last line names the first" \
  "0|approved;all recommended;all default|yes" "$FC_RC|$(fc_states reply:release)|$(fc_has "$(fc_out fc_flat)" 'Reply "approved"')"
fc_typed_id approved ${WF_M}a0; fc_reply
expect_eq "WF-1 …a plain approved answers the card (exit 0), approving the release on that message, its close keeping the words typed" "0|1|1|1" \
  "$RC|$(fc_nrel)|$(gc -F "message=${WF_M}a0" "$WF_P")|$(/usr/bin/grep -F '|key=reply:release|' "$FC_LOG" | gc -F '|typed=approved')"
fc_reset; wf_card; fc_ap "$WF_COPY"
expect_eq "WF-2 precondition: approve $WF_COPY with no ask opens one stating approved, recording nothing (exit 0)" "0|approved|0" "$RC|$(fc_states "approve:$WF_COPY")|$(fc_appr "$WF_COPY" | gc .)"
fc_page
expect_eq "WF-3 the card drawn next states its approval by its name, and its last line names that form" \
  "0|release: approved;all recommended;all default|yes" "$FC_RC|$(fc_states reply:release)|$(fc_has "$(fc_out fc_flat)" 'Reply "release: approved"')"
fc_typed_id approved ${WF_M}a1; fc_reply
expect_eq "WF-4 a plain approved, typed for the copy, answers nothing on the card: refused (exit 1), the release not approved, the page unanswered, the message unspent" \
  "1|0|0|0" "$RC|$(fc_nrel)|$(gc '^replied: ' "$WF_P")|$(fc_said ${WF_M}a1)"
expect_contains "WF-4b …and the refusal names the form the card's ask states" 'Reply "release: approved"' "$OUT"
fc_ap "$WF_COPY"
expect_eq "WF-5 …approve $WF_COPY still takes it (exit 0), closing its ask on that message" "0|1|1|yes" \
  "$RC|$(fc_appr "$WF_COPY" | gc .)|$(/usr/bin/grep -F "|ev=ask|key=approve:$WF_COPY|" "$FC_LOG" | gc -F "message=${WF_M}a1")|$([ "$(fc_said ${WF_M}a1)" -gt 0 ] && echo yes)"
fc_typed_id 'release: approved' ${WF_M}a2; fc_reply
expect_eq "WF-6 then release: approved answers the card (exit 0), approving the release on that message" "0|1|1" \
  "$RC|$(fc_nrel)|$(gc -F "message=${WF_M}a2" "$WF_P")"
# fails-when: a word typed to the page answers the card redrawn at a new head; a plain approved answers the release
# while another ask stated it approves it, by the reply or approve release, even once closed; or one typed before that
# ask opened does not.
wf_rel() { fc_typed_id "$1" "$2" "$3"; shift 3; poke "$RFC" "$@"; WF_R="$RC|$(fc_nrel)"; }  # <typed> <id> <year> <verb>...
fc_reset; wf_card; fc_page; fc_typed_id '1 approve' ${WF_M}b0
s57_commit "$RFC" CHANGELOG.md 'T2: again' >/dev/null; BIONIC_NOW_EPOCH=4102444800 fc_page; fc_ap release; WF_A="$RC"; fc_reply
expect_eq "WF-7 the card drawn again at a new head: 1 approve typed to the first page answers neither approve release nor the reply" "0|1|1|0" "$FC_RC|$WF_A|$RC|$(fc_nrel)"
wf_rel '1 approve' ${WF_M}b1 2101 reply
expect_eq "WF-7b …typed after it, it approves" "0|1" "$WF_R"
fc_reset; wf_card; fc_page; fc_ap "$WF_COPY"; wf_rel approved ${WF_M}b2 2099 reply
expect_eq "WF-8 the card's ask opened before the copy's: a plain approved is refused, unspent" "1|0|0" "$WF_R|$(fc_said ${WF_M}b2)"
expect_eq "WF-8b …naming release: approved and the copy's question" "yes|yes" "$(fc_has "$OUT" '"release: approved"')|$(fc_has "$OUT" "$WF_COPY: approved")"
wf_late() { BIONIC_NOW_EPOCH=4102444800 wf_rel "$WF_COPY: approved" ${WF_M}c$1 2099 approve "$WF_COPY"; wf_rel approved ${WF_M}d$1 2101 "${@:2}"; WF_R="$WF_R|$(fc_appr release | gc ${WF_M}d$1)"; }  # <n> <verb>...
wf_late 1 reply
expect_eq "WF-8c …still refused once the copy's ask closed in 2100, and approved typed after it approves" "0|1|1" "$WF_R"
wf_9() { fc_plan "$FC_GOOD"; fc_typed; fc_relask; fc_ap "$WF_COPY"; wf_rel approved ${WF_M}b4 2099 approve release; }
wf_9
expect_eq "WF-9 approve release, a copy's ask opened after its own: a plain approved is refused, naming release: approved" "1|0|yes" "$WF_R|$(fc_has "$OUT" '"release: approved"')"
wf_rel 'release: approved' ${WF_M}b5 2099 approve release
expect_eq "WF-9b …and release: approved approves" "0|1" "$WF_R"
wf_9; wf_late 2 approve release
expect_eq "WF-9c …as WF-8c, by approve release" "0|1|1" "$WF_R"
fc_reset; wf_card; fc_page; fc_typed_id approved ${WF_M}b6; BIONIC_NOW_EPOCH=4102444800 fc_ap "$WF_COPY"; fc_reply
expect_eq "WF-9d approved typed before a copy's ask opened answers the card" "0|1" "$RC|$(fc_nrel)"
WF_MUT="$TMPROOT/wf-mut"; fc_copy "$WF_MUT"; ln -sf ../hooks "$WF_MUT/payload"; { echo '[ "$1" != release ] || exit 64'; cat "$FC_LIB/../card.sh"; } > "$WF_MUT/payload/scripts/card.sh"
wf_card; POKER="$WF_MUT/hooks/session-poker.sh" fc_page; WF_A="$FC_RC|$(fc_states reply:release)"; fc_page
expect_eq "WF-10 a draw card.sh refuses opens no ask, and the next opens it" "2||0|approved;all recommended;all default" "$WF_A|$FC_RC|$(fc_states reply:release)"

section "§SHOWN: a page before its asks, withdrawn when early"
wf_card; ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" release-approval "$PFC" ) 2>&1 | true
expect_eq "SH-1 a draw cut off by its reader leaves page and ask" "release-approval-$FC_H8.md|approved;all recommended;all default" "$(fc_pages)|$(fc_states reply:release)"
fc_ask budget:tests 'tests over'; fc_page
expect_eq "SH-2 drawn again, the card lists the budget's ask, not its own" "0|1" "$FC_RC|$(fc_out gc 'Not by reply')"
fc_crit w-late adversarial record/wave-x/adversarial.md; fc_page; fc_typed_id "$FC_WR" ${WF_M}e0; fc_reply; SH_R="$RC|$(fc_has "$OUT" "was withdrawn")"; fc_ap release
expect_eq "SH-3 an early draw withdraws the page: no reply or approve release approves, and the refusal says it was withdrawn" "1|yes|0" "$SH_R|$(fc_nrel)"
fc_reset; fc_unpage; fc_retype

section "§PROVEN: the release is approved and published only on a proven version, and a refusal names the follower's state and the next step (AC-4.1)"
# fails-when: approve or publish goes on over a version no whole run proves, or a refusal names no follower state;
# a version a whole run proves is refused.
pv_plan() { fc_plan "$1
$(fc_reads "$FC_C")"; }  # <events> -> the run at the working head with its readings
pv_has() { local r; r="$(fc_has "$1" "$2")"; printf '%s' "${r:-no}"; }  # <haystack> <needle> -> yes or no
pv_signed() { printf 'run/v1|ev=approval|key=release|head=%s|by=me|said=ship|at=2026-10-12T14:00:00Z\n' "${1:-$FC_R}" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"; }  # [<head>] -> the log holds an approval of the release at the working head
pv_ap() { fc_relask; fc_typed_id approved "60000000-0000-4000-8000-0000000001$1"; fc_ap release; }  # <n> -> the approval tried on the typed answer
FC_PVF="run/v1|ev=follow|head=$FC_R|result=red|log=record/wave-x/follow-$FC_R.log|red=a.test.sh|at=2026-10-12T12:50:00Z"
pv_plan "$(fc_floor "$FC_B")"; pv_ap 01
expect_eq "PV-1 AC-4.1 a whole run behind the working head, no follower started: approve release is refused (exit 1), none written, the follower's state and the next step named" "1|0|yes|yes" \
  "$RC|$(fc_nrel)|$(fc_has "$OUT" 'the follower not started')|$(fc_has "$OUT" 'the next tick starts it')"
pv_plan "$(fc_floor "$FC_B")
$FC_PVF"; pv_ap 02
expect_eq "PV-2 …a red result of the follower at that head: refused, naming it red and on which file" "1|0|yes" "$RC|$(fc_nrel)|$(fc_has "$OUT" "red at ${FC_R:0:8} on a.test.sh")"
pv_plan "$(fc_floor "$FC_B")"
PV_LOCK="$(fc_lib '. "$1/line.sh"; . "$1/follow.sh"; _follow_lock "$(line_record "$2")"')"; mkdir -p "$PV_LOCK"; printf '%s:\n' "$$" > "$PV_LOCK/holder"; printf '%s\n' "$FC_R" > "$PV_LOCK/head"
pv_ap 03
rm -rf "$PV_LOCK"
expect_eq "PV-3 …a follower running at it: refused, naming it running and to ask again when it has finished" "1|0|yes|yes" \
  "$RC|$(fc_nrel)|$(fc_has "$OUT" "the follower runs at ${FC_R:0:8}")|$(fc_has "$OUT" 'ask again when it has finished')"
pv_plan "$(fc_floor "$FC_B")"; pv_signed
poke "$RFC" publish
expect_eq "PV-4 publish over that version, an approval of it in the log: refused (exit 1) on the version, nothing pushed" "1|yes|no" "$RC|$(fc_has "$OUT" 'publish leaves the machine only on a proven version')|$(pv_has "$OUT" 'no remote named origin')"
fc_plan "$FC_GOOD"; pv_signed
poke "$RFC" publish
expect_eq "PV-5 …a whole run at the head proves it: publish is not refused on the version, and goes on to the next step, which ends at the missing remote with nothing pushed" "no|yes" \
  "$(pv_has "$OUT" 'only on a proven version')|$(pv_has "$OUT" 'no remote named origin')"
fc_plan "$FC_GOOD"; pv_ap 05
expect_eq "PV-6 …and approve release on it goes on (exit 0), writing the approval" "0|1" "$RC|$(fc_nrel)"
# fails-when: the release is approved with a change no reviewer has read, or the refusal names no range and no record.
PV_D="$(s57_commit "$RFC" lib/x.sh 'T4: a change after the reads')"
fc_plan "$(fc_floor "$PV_D")
$(fc_reads "$FC_C")"; pv_ap 07
expect_eq "PV-7 AC-17.3 a whole run proves the head, and the reviews read to C alone: approve release is refused (exit 1), none written, naming the unread range and the record that reads it" \
  "1|0|yes|yes" "$RC|$(fc_nrel)|$(pv_has "$OUT" "${FC_C:0:8}..${PV_D:0:8}")|$(pv_has "$OUT" 'record/wave-x/adversarial')"
fc_page --preview
expect_eq "PV-7b …and the card asks no release, saying why" "yes" "$(fc_has "$(printf '%s' "$FC_OUT" | tr '\n' ' ' | tr -s ' ')" "is not asked: a change is unread")"
# fails-when: a proven version whose tests carry a file whose header says timed is asked, approved or published with no
# green timed run at it (PV-8 to PV-10), or with a red one (PV-11); or one with a green timed run is still refused (PV-12).
printf '#!/bin/bash\nexit 0\n' > "$RFC/tests/run.sh"
printf '#!/bin/bash\n# tests/t.test.sh — holds a clock against a limit.\n%s\nexit 0\n' "# $(printf timed)" > "$RFC/tests/t.test.sh"
( cd "$RFC" && git add tests/run.sh tests/t.test.sh && git commit -qm 'T1: the runner and a timed file' ) >/dev/null 2>&1; FC_T="$(git -C "$RFC" rev-parse HEAD)"
pv_timed() { fc_line timed "$FC_T" 2026-10-12T12:40:00Z "record/wave-x/timed-$FC_T.log|rc=$1${2:+|owed=$2}"; }  # <rc> [<owed>] -> the follower's timed proof at FC_T
PV_T="$(fc_floor "$FC_T")
$(fc_reads "$FC_T")"
fc_plan "$PV_T"; pv_ap 07
expect_eq "PV-8 AC-4.2 a version a whole run proves, its tests holding a timed file with no timed run: approve release is refused (exit 1), none written, naming the timed files and when they run" \
  "1|0|yes|yes" "$RC|$(fc_nrel)|$(fc_has "$OUT" "its timed files have no run at ${FC_T:0:8}")|$(fc_has "$OUT" 'they run alone once no build task is open')"
fc_unpage; fc_plan "$PV_T"; fc_page
expect_contains "PV-9 …the card does not ask the release, and says why" "is not asked: the version ${FC_T:0:8} is not proven: its timed files have no run at ${FC_T:0:8}" "$FC_RC $(fc_out fc_flat) $FC_ERR"
fc_plan "$PV_T"; pv_signed "$FC_T"; poke "$RFC" publish
expect_eq "PV-10 …publish over it, an approval of it in the log, is refused on the version naming the timed files, nothing pushed" "1|yes|no" \
  "$RC|$(fc_has "$OUT" "only on a proven version: the version ${FC_T:0:8} is not proven: its timed files have no run")|$(pv_has "$OUT" 'no remote named origin')"
fc_plan "$PV_T
$(pv_timed 1 t.test.sh)"; pv_ap 10
expect_eq "PV-11 …a red timed run at it: refused, naming the red file and its log" "1|0|yes" \
  "$RC|$(fc_nrel)|$(fc_has "$OUT" "its timed files ran red at ${FC_T:0:8} on t.test.sh (record/wave-x/timed-$FC_T.log)")"
fc_plan "$PV_T
$(pv_timed 0)"; pv_ap 11
expect_eq "PV-12 …a green timed run at it: approve release goes on (exit 0), writing the approval" "0|1" "$RC|$(fc_nrel)"
fc_reset; fc_unpage; fc_retype

finish
