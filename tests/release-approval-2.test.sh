#!/bin/bash
# tests/release-approval-2.test.sh — release approval card, part 2: the merge's proof, and the settlement the release approval writes.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/release-approval.prelude.sh"

section "§JUDGE: the Tests block prints the full pass's state and the head's proof, and the release approval settles a head no pass proved"
# fails-when: the page reads covered or green over a whole run behind the head, names a suite still owed, or leaves landings uncounted;
# a merge decision apart from the release is put; the reply writes no settlement at the head; or `current 8 --check` passes before it, or refuses after.
git -C "$RFC" reset -q --hard "$FC_F6"
fc_published T6 "$FC_F6" > "$FC_SEED"
fc_judge_plan() {  # <floor's owed suites> -> PFC: the whole run at C left <suites> red
  fc_plan "$(fc_floor "$FC_C" "$1")
$(fc_reads "$FC_C")
run/v1|ev=born|row=T6|reason=review S3 off|finding=record/wave-x/adversarial.md#1|at=2026-10-12T12:45:00Z" "" fc_t6_row
}
fc_settle() { fc_appr settlement; }
fc_dec() { fc_table | /usr/bin/grep -F "|key=approve:$1|" | sed -n 's/^release-approval\/v1|dec=\([0-9]*\)|.*/\1/p'; }  # <name> -> its decision's number
fc_judge_plan a.test.sh
expect_eq "JUDGE-00 precondition: the page stands at 15 with no State, and T6's row and landing are the run's" \
  "15|0|state=landed|commit=$FC_F6" "$(sed -n 's/^canonical_sdlc_version: //p' "$PFC")|$(gc '^## SDLC State' "$PFC")|$(bash "$FC_READER" "$PFC" status T6 | /usr/bin/grep -E '^(state|commit)=' | paste -sd'|' -)"
fc_page --preview
expect_contains "JUDGE-0 precondition: the Tests section renders the whole-suite line" "whole suite: " "$(fc_under Tests)"
expect_contains "JUDGE-1 a red the whole run left and a later landing greened: the page sets the run in the head's place, the two landings since counted, the red named with the landing that greened it" "✅ whole suite: no whole run at ${FC_F6:0:8}: in its place ?/? at ${FC_C:0:8}, 2 landings since; red there: a.test.sh green since at ${FC_F6:0:8} (T6)" "$(fc_tests)"
expect_eq "JUDGE-1b …and the word red is on the line, never covered" "1|0" "$(fc_under Tests | fc_flat | gc -w 'red')|$(fc_under Tests | fc_flat | gc 'covered')"
expect_eq "JUDGE-1c …and the release is the one approval the merge asks: no merge decision apart from it" "yes|" \
  "$(fc_has "$(fc_decisions | fc_flat)" 'Release 1.0.0')|$(fc_has "$(fc_decisions | fc_flat)" 'Merge without')"
fc_reset
rm -f "$FC_SEED"
fc_plan "$(fc_floor "$FC_C" a.test.sh)
$(fc_reads "$FC_C")"
fc_page --preview
expect_contains "JUDGE-2 the control: no landing greened it, the page marks the run in the head's place red, its red not since, one landing since" "✖️ whole suite: no whole run at ${FC_R:0:8}: in its place ?/? at ${FC_C:0:8}, 1 landing since; red there: a.test.sh not since" "$(fc_tests)"
expect_contains "JUDGE-2b …names the suite the whole run left red, and its exit" "needs: the pass — a fix row for a.test.sh, then the pass" "$(fc_tests)"
expect_absent "JUDGE-2c …and does not read covered" "covered" "$(fc_tests)"
expect_contains "JUDGE-2d …and the card puts its decisions, the release among them" "Release 1.0.0" "$(fc_decisions | fc_flat)"
fc_unpage
# fails-when: the printer reads green only at the pass's own head, so the card asks the merge at a docs head.
# ck_ans -> the checked advance's answer from RC and OUT: 0 advance, 1 refuse, x<exit> a check that exited non-zero.
ck_ans() {
  case "$RC:$(printf '%s\n' "$OUT" | awk 'index($0, "--check: would advance") { print "advance"; exit }
      index($0, "--check: would refuse") { print "refuse"; exit }')" in
    0:advance) printf 0 ;; 0:refuse) printf 1 ;; *) printf 'x%s' "$RC" ;;
  esac
}
fc_c8() { poke "$RFC" current 8 --check; }
ck_said() { [ "$(ck_ans)" = 0 ] || printf '      current 8 --check said: %s\n' "$(printf '%s\n' "$OUT" | tail -4)"; }
fc_mu() { fc_lib 'proof_merge_ask "$2" "$3" "$4"; echo "rc=$?"' "$1" | paste -sd'|' -; }  # <head> -> its line, then rc=
fc_plan "$FC_GOOD"
FC_J4="$(s57_commit "$RFC" README.md 'prose past the whole run')"
fc_page; FC_J4T="$(/usr/bin/grep '^release-approval/v1|dec=' "$FC_REC/release-approval-${FC_J4:0:8}.md" 2>/dev/null)"
expect_eq "JUDGE-4 precondition: one docs commit past the whole run, the card renders (exit 0) and its table holds the release approval" "0|yes" "$FC_RC|$(fc_has "$FC_J4T" '|key=approve:release|')"
expect_contains "JUDGE-4b the Tests line sets the whole run in the head's place, marked green, the landing since counted" "✅ whole suite: no whole run at ${FC_J4:0:8}: in its place ?/? at ${FC_R:0:8}, 1 landing since" "$(fc_tests)"
FC_J4M="$(fc_mu "$FC_J4")"; fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"
expect_eq "JUDGE-4d …proof_merge_ask exits 1 at that head, printing nothing; over a whole run at B it asks at the code head C, naming the commit no run proved and T1, whose landing the log holds" "rc=1|1 of 1 landing not covered since green at ${FC_B:0:8}: ${FC_C:0:8}; commit ${FC_C:0:12} (row T1) is not proved: no run of its row's suites is recorded at it|rc=0" "$FC_J4M|$(fc_mu "$FC_C")"
fc_plan "$FC_GOOD"; fc_page; fc_typed "$FC_WD"
fc_reply; FC_J4_REPLY="$RC"
fc_c8; FC_WN_GREEN="$(ck_ans)"
FC_WD_GREEN=no; [ -z "$(fc_settle)" ] || FC_WD_GREEN=yes
expect_eq "JUDGE-4e …the reply that takes every default replays (exit 0), approving the release with no settlement, and current 8 --check is admitted (exit 0)" "0|1||0" "$FC_J4_REPLY|$(fc_nrel)|$(fc_settle)|$(ck_ans)"
ck_said
fc_reset; fc_retype; fc_unpage
fc_published T1 "$FC_C" > "$FC_SEED"
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"
fc_page
FC_J3N="$(fc_dec release)"
fc_c8
FC_J3_PRE="$RC|$OUT"
expect_eq "JUDGE-3 precondition: the head is past the whole run, the card renders (exit 0) and its table holds the release approval" "0|yes" "$FC_RC|$([ -n "$FC_J3N" ] && echo yes)"
expect_contains "JUDGE-3b …current 8 --check refuses before any reply, naming the release approval's number on the page as the exit" "needs: the user — reply ${FC_J3N:-<n>} on the release card (" "$FC_J3_PRE"
FC_J3W="${FC_J3N:-0} withhold, rest default"
fc_typed "$FC_J3W"
fc_reply
expect_eq "JUDGE-3d a reply that withholds the release and takes every other default replays (exit 0), writing no release line and no settlement" "0||" "$RC|$(fc_appr release)|$(fc_settle)"
fc_c8; FC_WN_COV="$(ck_ans)"
expect_eq "JUDGE-3e …and current 8 --check still refuses (exit 0: would refuse), on the regression alone" "1|1" "$(ck_ans)|$(printf '%s\n' "$OUT" | gc -E '^regression	unproved	')"
expect_contains "JUDGE-3f …naming the person's exit" "or wait for the pass" "$OUT"
fc_page
FC_J3N="$(/usr/bin/grep -F '|key=approve:release|' "$FC_REC/release-approval-$FC_H8-2.md" 2>/dev/null | sed -n 's/^release-approval\/v1|dec=\([0-9]*\)|.*/\1/p')"
FC_J3M="${FC_J3N:-0} approve"
fc_typed "$FC_J3M"
fc_reply
expect_eq "JUDGE-3g the card put again asks the release first, and reply ${FC_J3M} replays it (exit 0)" "1|0" "${FC_J3N:-}|$RC"
expect_regex "JUDGE-3h AC-4.3 …writing the settlement at the working head, resting on the whole run and each landing since, with the user's words" "^run/v1\\|ev=approval\\|key=settlement\\|by=$GIT_AUTHOR_NAME\\|head=$FC_R\\|rests=$FC_B,$FC_C,$FC_R\\|said=$FC_J3M\\|v=[^|]+\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z\$" "$(fc_settle | log_untag)"
expect_eq "JUDGE-3i …closing the release's ask on the person's ledger" "" "$(fc_owed | /usr/bin/grep -x 'approve:release')"
FC_WD_COV=no; [ -z "$(fc_settle)" ] || FC_WD_COV=yes
fc_c8; FC_WY_COV="$(ck_ans)"
expect_eq "JUDGE-3j …after which current 8 --check passes (exit 0)" "0" "$(ck_ans)"
ck_said
s57_commit "$RFC" README.md 'prose past the approval' >/dev/null
fc_c8
expect_eq "JUDGE-3k the head moves past it by prose: the release still holds, the settlement is stale, and current 8 --check refuses on the regression again" "1|1" "$(ck_ans)|$(printf '%s\n' "$OUT" | gc -E '^regression	unproved	')"
fc_reset
fc_retype
fc_unpage
# fails-when: the Tests block filters the record's runs to the planned ones, so the unplanned run or the merged one is
# absent; or it drops the landings since the last whole run.
fc_run() { printf 'run/v1|ev=run|log=record/wave-x/%s.log|head=%s|dirty=0|rc=0|sha256=0|starter=orchestrator|%s|at=2026-10-12T10:%s:00Z\n' "$@"; }  # <log> <head> <answer fields> <minute>
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")
$(fc_run point-T5 "$FC_B" answers=T5 10)
$(fc_run unplanned "$FC_B" 'answers=unplanned|reason=a shared file changed' 20)
$(fc_run merged "$FC_B" 'answers=T9,T10|why=one run serves both' 30)"
fc_page; FC_J5="$(fc_tests)"; FC_J5R="$(fc_facts run | fc_flat)"
expect_eq "JUDGE-5 AC-4.5 AC-9.1 the record names each run with its head and what it answered, the reason or the why, the Tests block counts them in one line and the landings since in one more, with no suite list" \
  "0|yes|yes|yes|1|yes||" "$FC_RC|$(fc_has "$FC_J5R" "run ${FC_B:0:8} rc=0 answers=T5")|$(fc_has "$FC_J5R" "answers=unplanned reason=a shared file changed")|$(fc_has "$FC_J5R" "answers=T9,T10 why=one run serves both")|$(fc_count "$(fc_facts run | gc .) runs behind the whole-suite line")|$(fc_has "$FC_J5" "2 landings since the whole run: 1 green, 0 red, 0 with no run, 1 prose or release")|$(fc_has "$FC_J5" "suites=")|$(fc_has "$FC_J5" "answers=T5")"

section "§IN-PLACE: with no whole run at the head the Tests line names what stands in its place: the last whole run's count and head, the landings since, and each of its reds with the landing that ran it green since"
# fails-when: the line names no count, or reads the whole suite red when every red of the floor ran green since; or a batch commit is named by one of its rows.
printf 'head=%s dirty=0\nPASS: b.test.sh\nGating: 2 passed, 1 failed\nFailed:\n    - tests/a.test.sh (rc=1)\nrc=1\n' "$FC_C" > "$FC_REC/floor.log"
IP_L="$(s57_commit "$RFC" lib/x.sh 'T5: the fix that greens a')"
ip_landed() {  # <commit> <row>... -> each row's landing at <commit>, green on a.test.sh, published there
  local c="$1" r; shift
  for r in "$@"; do fc_published "$r" "$c"; done
}
ip_t5_row() {  # <page> -> the page with T5's Tasks row after T2's, dispatched
  fc_after_t2 "$1" '| T5 | 4 | build | fix the a red · born: regression | — | 30 | REQ-1 | lib/x.sh | — |'
  printf 'run/v1|ev=dispatch|row=T5|name=implementor|at=\n' >> "$FC_EV"
}
ip_plan() { fc_plan "$(fc_floor "$FC_C" a.test.sh)
$(fc_reads "$FC_C")" "" ip_t5_row; }
ip_whole() { bash -c '. "$1/roots.sh"; . "$1/proof.sh"; proof_whole_text "$2" "$3"' _ "${2:-$FC_LIB}" "$PFC" "$RFC" 2>/dev/null; }  # [<head>] [<lib>] -> the whole-run line
ip_line() {  # -> the card's whole-suite line from its mark, joined with the lines it is split onto
  fc_under Tests | awk 'on && /^[a-z]/ { s = s " " $0; next } on { exit }
    index($0, "whole suite: ") { s = $0; sub(/^ +/, "", s); on = 1 } END { print s }'
}
ip_landed "$IP_L" T5 > "$FC_SEED"; ip_plan
IP_WANT="no whole run at ${IP_L:0:8}: in its place 2/3 at ${FC_C:0:8}, 2 landings since; red there: a.test.sh green since at ${IP_L:0:8} (T5)"
expect_eq "ip0 precondition: the floor's log counts 2/3 with a.test.sh red, and the head is two first-parent commits past it" "a.test.sh|2/3|2" \
  "$(bash -c '. "$1/proof.sh"; proof_floor_owed "$2"; proof_floor_owed "$2" count' _ "$FC_LIB" "$FC_REC/floor.log" | paste -sd'|' -)|$(git -C "$RFC" rev-list --first-parent --count "$FC_C..$IP_L")"
fc_page --preview; IP_CARD="$(ip_line)"
expect_nonempty "ip1 precondition: the card renders its whole-suite line" "$IP_CARD"
expect_contains "(ip1) the Tests line reads no whole run at <h8>: in its place 2/3 at <F8>, 2 landings since; red there: a.test.sh green since at <L8> (T5)" "whole suite: $IP_WANT" "$IP_CARD"
expect_eq "(ip2) no ✖️ whole suite line when every red of the floor ran green since" "✅ whole suite: $IP_WANT|" "$IP_CARD|$(fc_has "$IP_CARD" '✖️')"
IP_M="$TMPROOT/ip-mut"
fc_copy "$IP_M"
ip_mutant() {  # <sed program> -> the copy's proof.sh is the real one under <sed program>; prints 1 when that changed it
  sed "$1" "$FC_LIB/proof.sh" > "$IP_M/payload/scripts/lib/proof.sh"
  cmp -s "$FC_LIB/proof.sh" "$IP_M/payload/scripts/lib/proof.sh" && echo 0 || echo 1
}
ip_mut_card() { local p="$POKER"; POKER="$IP_M/hooks/session-poker.sh"; fc_page --preview; POKER="$p"; ip_line; }
IP_M1="$(ip_mutant 's/^\( *\)cnt="\$(proof_floor_owed .*$/\1cnt=""/')"
IP_M1_CARD="$(ip_mut_card)"
expect_eq "ip1m precondition: the plant changed the copy's printer, and its card still draws a whole-suite line" "1|yes" "$IP_M1|$([ -n "$IP_M1_CARD" ] && echo yes)"
expect_ne "(ip1m) the floor printed without its count fails ip1" "✅ whole suite: $IP_WANT" "$IP_M1_CARD"
IP_M2="$(ip_mutant '/o="\$(_proof_open_reds "\$plan" "\$tree" "\$fc" "\$c" "\$o")"/d')"
IP_M2_CARD="$(ip_mut_card)"
expect_eq "ip2m precondition: the plant changed the copy's judge, and its card still draws a whole-suite line" "1|yes" "$IP_M2|$([ -n "$IP_M2_CARD" ] && echo yes)"
expect_contains "(ip2m) the judge answering red before asking the closes draws the whole suite ✖️" "✖️ whole suite: " "$IP_M2_CARD"
ip_landed "$IP_L" T3 T5 > "$FC_SEED"; ip_plan
expect_eq "(ip3) a batch commit that published T3 and T5 is named (T3,T5)" \
  "no whole run at ${IP_L:0:8}: in its place 2/3 at ${FC_C:0:8}, 2 landings since; red there: a.test.sh green since at ${IP_L:0:8} (T3,T5)" "$(ip_whole)"
fc_reset
rm -f "$FC_SEED" "$FC_REC/floor.log" "$FC_REC"/release-approval-*.md

section "§WORD: the release approval settles absence: it writes the settlement on exactly the floors the gate honours it on, covered or uncovered, never owed"
# fails-when: the approval writes a settlement current 8 --check will not honour, or none where it will; words never typed write one; or the owed refusal names a reply.
fc_fj() { fc_lib '_proof_floor_judge "$2" "$3" "$4"' "$FC_R"; }
fc_judged() { fc_fj | cut -f1; }
fc_regline() { printf '%s\n' "$OUT" | /usr/bin/grep -E '^regression	'; }
rm -f "$FC_SEED"
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"
expect_eq "WORD-0 precondition: with no run recorded for T1's code commit, the judge reads the head uncovered" "uncovered" "$(fc_judged)"
fc_page
FC_WDN="$(fc_dec release)"
expect_eq "WORD-1 at an uncovered head the card renders (exit 0); the number its table gives the release is the one the judge's exit reads (proof_merge_decision)" "0|${FC_WDN:-none}" \
  "$FC_RC|$(fc_lib 'proof_merge_decision "$2" "$3" "$4"' "$FC_R")"
FC_WDM="${FC_WDN:-0} approve, rest default"
fc_typed; fc_reply; FC_WDU="$RC|$(fc_settle)"; fc_c8
expect_eq "WORD-1b AC-4.3 the reply with no answer the person typed after the card: refused (exit 1), no settlement written, and current 8 --check still refuses" "1||1" "$FC_WDU|$(ck_ans)"
fc_typed "$FC_WDM"; fc_reply
expect_regex "WORD-1c AC-4.3 typed, reply ${FC_WDM} replays (exit 0), writing the settlement at the head with the runs it rests on and the user's words" "^0\\|run/v1\\|ev=approval\\|key=settlement\\|by=$GIT_AUTHOR_NAME\\|head=$FC_R\\|rests=$FC_B,$FC_C,$FC_R\\|said=$FC_WDM\\|v=[^|]+\\|at=[0-9T:Z-]+\$" "$RC|$(fc_settle | log_untag)"
FC_WD_UNC=no; [ -z "$(fc_settle)" ] || FC_WD_UNC=yes
fc_c8; FC_WY_UNC="$(ck_ans)"
expect_eq "WORD-1d …and current 8 --check is admitted (exit 0) over the uncovered floor" "0" "$(ck_ans)"
/usr/bin/grep -v '|ev=approval|key=settlement|' "$FC_LOG" > "$FC_LOG.new"; mv "$FC_LOG.new" "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
fc_c8; FC_WN_UNC="$(ck_ans)"
expect_eq "WORD-1e …the settlement taken out, the release approval kept: refused (exit 0: would refuse) on the regression unproved, so the settlement is what admits" "1|unproved" "$(ck_ans)|$(fc_regline | cut -f2)"
fc_retype; fc_unpage
fc_plan "$(fc_floor "$FC_C" a.test.sh)
$(fc_reads "$FC_C")"
expect_eq "WORD-2 precondition: the whole run at C left a.test.sh red and nothing greened it since: the judge reads the head owed" "owed" "$(fc_judged)"
fc_typed_id approved 60000000-0000-4000-8000-000000000001; fc_ap release
expect_eq "WORD-2d with no release card's ask open, the typed answer approves nothing (exit 1), naming what opens the ask" "1|0|yes" "$RC|$(fc_nrel)|$(fc_has "$OUT" 'release-approval, opens it')"
fc_relask; fc_c8; FC_WN_OWED="$(ck_ans)"; fc_ap release
FC_WD_OWED=no; [ -z "$(fc_settle)" ] || FC_WD_OWED=yes
fc_c8; FC_WY_OWED="$(ck_ans)"
expect_eq "WORD-2e with the release approved at the head, no settlement is written and current 8 --check refuses (exit 0: would refuse) on the regression owed" "1|1|owed" "$(fc_nrel)|$(ck_ans)|$(fc_regline | cut -f2)"
expect_contains "WORD-2f …the refusal names the pass as the exit" "needs: the pass — a fix row for a.test.sh, then the pass" "$(fc_regline)"
expect_absent "WORD-2g …and names no reply" "reply" "$(fc_regline)"
fc_wrow() { local h=no; [ "$3" = 0 ] || [ "$4" != 0 ] || h=yes; printf '%s:draw=%s:honour=%s ' "$1" "$2" "$h"; }  # <state> <draw> <exit without the word> <with it, or -> -> one cell
FC_WT="$(fc_wrow covered "$FC_WD_COV" "$FC_WN_COV" "$FC_WY_COV")$(fc_wrow uncovered "$FC_WD_UNC" "$FC_WN_UNC" "$FC_WY_UNC")$(fc_wrow owed "$FC_WD_OWED" "$FC_WN_OWED" "$FC_WY_OWED")$(fc_wrow green "$FC_WD_GREEN" "$FC_WN_GREEN" -)"
expect_eq "WORD-3 the table: the settlement written and honoured on covered and uncovered, neither on owed, needed on green by neither" \
  "covered:draw=yes:honour=yes uncovered:draw=yes:honour=yes owed:draw=no:honour=no green:draw=no:honour=no " "$FC_WT"
expect_eq "WORD-3b …each row read from the check's answers (1 would refuse, 0 would advance): covered and uncovered refused without the settlement and admitted with it, owed refused with the release approved, green admitted without it" \
  "1/0|1/0|1/1|0" "$FC_WN_COV/$FC_WY_COV|$FC_WN_UNC/$FC_WY_UNC|$FC_WN_OWED/$FC_WY_OWED|$FC_WN_GREEN"
expect_eq "WORD-3c AC-4.4 one predicate: what the card asks and what approve admits and settles are both proof_settle_asked, defined once; no merge-unproved name is left in the code" "1|1|1|0" \
  "$(gc '^proof_settle_asked()' "$FC_LIB/proof.sh")|$(gc 'proof_settle_asked "$PV_PLAN"' "$BIONIC_HOOKS_DIR/poker/plan.sh")|$(gc 'proof_settle_asked "$PV_PLAN"' "$BIONIC_HOOKS_DIR/poker/proof.sh")|$(cat "$FC_LIB/proof.sh" "$BIONIC_HOOKS_DIR"/poker/*.sh "$FC_LIB/../card.sh" | gc merge-unproved)"

section "§OWED-FIRST: the red the whole run left outranks a commit no run proved: the floor reads owed, settled and honoured nowhere"
# fails-when: past a floor whose owed suite no landing greened, a code commit no run proved leaves the judge covered, so the release approval settles over a known red; or the same where the floor is not in the head's history.
fc_plan "$(fc_floor "$FC_B" a.test.sh)
$(fc_reads "$FC_C")"
expect_eq "OF-1 a whole run at B left a.test.sh red and T1's code at C has no run: the judge reads the head owed, naming the suite" "owed	a.test.sh" "$(fc_fj)"
expect_eq "OF-1b …proof_merge_ask exits 2 there, printing the owed suite and no merge line" "a.test.sh|rc=2" "$(fc_mu "$FC_R")"
fc_relask; fc_typed_id approved 60000000-0000-4000-8000-000000000002; fc_ap release
fc_c8
expect_eq "OF-3 the release approved at the head writes no settlement: current 8 --check refuses (exit 0: would refuse) on the regression owed, never covered" "1|1|owed|" "$(fc_nrel)|$(ck_ans)|$(fc_regline | cut -f2)|$(fc_settle)"
expect_contains "OF-3b …naming the pass or a fix row as the exit" "needs: the pass — a fix row for a.test.sh, then the pass" "$(fc_regline)"
expect_absent "OF-3c …and no reply" "reply" "$(fc_regline)"
FC_OFX="$(git -C "$RFC" commit-tree -p "$FC_B" -m 'a whole run off the head line' "$FC_C^{tree}")"
fc_plan "$(fc_floor "$FC_OFX" a.test.sh)
$(fc_reads "$FC_C")"
expect_eq "OF-4 a floor not in the head's history keeps its red: the judge reads owed, and the ask draws nothing" "owed	a.test.sh|a.test.sh|rc=2" "$(fc_fj)|$(fc_mu "$FC_R")"
fc_unpage

fc_published T1 "$FC_C" > "$FC_SEED"; fc_unpage
fc_retype words

section "§UNPROVED-ASK: the card's one approval is one approve admits, where an integrate row waits on the release and where none does"
# fails-when: approve admits the release only where an open integrate row reads it, so the reply the card asks on the plan whose row is dropped is refused; or the card asks a merge decision apart from the release.
fc_ua_row() {  # <page> -> the integrate row reading no approval, as FC_UA_ST says
  fc_inplace "$1" sed 's/^\(| T3 | 8 | integrate | merge into main | \)approval:merge |/\1— |/'
  [ "$FC_UA_ST" != dropped ] || printf 'run/v1|ev=drop|row=T3|why=dropped|at=\n' >> "$FC_EV"
}
fc_ua() {  # [<integrate row's status>] -> PFC: the covered world
  FC_UA_ST="${1:-pending}"; fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")" "" fc_ua_row
}
for FC_UAS in pending dropped; do
  fc_ua "$FC_UAS"; fc_page; FC_UAN="$(fc_dec release)"
  FC_UAM="${FC_UAN:-0} approve, rest default"; fc_typed "$FC_UAM"
  fc_reply
  expect_eq "UA-1 AC-4.4 integrate row $FC_UAS: the card asks the release and no merge-unproved, and the reply approving it replays (exit 0), writing the settlement at the head" \
    "yes|0|0|1" "$([ -n "$FC_UAN" ] && echo yes)|$(fc_keys | gc merge-unproved)|$RC|$(fc_settle | gc "|head=$FC_R|")"
done
FC_AT='|by=me|at=2026-10-12T14:00:00Z'; fc_ua; printf 'run/v1|ev=approval|key=%s|head=%s%s\n' release "$FC_R" "$FC_AT" settlement "$FC_R" "$FC_AT" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
FC_S0="$(cksum < "$PFC")"; fc_ap release; FC_UA1="$RC|$(cksum < "$PFC")"
fc_plan "$(fc_floor "$FC_B")" '/|ev=approval|key=step3|/d'; printf 'run/v1|ev=approval|key=step3%s\n' "$FC_AT" >> "$FC_LOG"; FC_S1="$(cksum < "$PFC")"; fc_ap plan
expect_eq "UA-1b an approval the log holds at the working head, settled there, and the plan's, is not given again (exit 1), the plan unchanged" "1|$FC_S0|1|$FC_S1" "$FC_UA1|$RC|$(cksum < "$PFC")"
fc_plan "$FC_GOOD" 's/| approval:merge |/| approval:merge, approval:size-room |/'; fc_page
expect_eq "UA-2 a size room an open row waits on is no numbered answer: the card names the command that states it" "0|yes|0" \
  "$FC_RC|$(fc_has "$(fc_out fc_flat)" 'reply "size-room <n>"')|$(fc_keys | gc size-room)"
fc_retype
fc_unpage "$FC_SEED"

section "§COVERED: a failed review its fix landing answered stays failing, with the reason unconfirmed, and the judge, the card and the sitrep read one state"
# fails-when: the judge rewrites the failed result from its fixed findings, so the question reads covered after the fix landed; a fix answering one of two findings reads unconfirmed; the card or the sitrep reads a state the judge does not.
printf 'question: adversarial\nresult: fail\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/x.sh:1 the x writer drops its error\nshown: 1 bash tests/a.test.sh\nsentence: 1 an error in the x writer goes unreported\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_C:0:10}" > "$FC_REC/adversarial-fail.md"
FC_CV_FAIL="$(fc_line review "$FC_C" 2026-10-12T12:30:00Z record/wave-x/adversarial-fail.md adversarial w-read fail piece)"
cv_reviews() { fc_under Reviews | fc_flat; }
cv_line() {  # <question> -> its line of the Reviews section, unfolded
  cv_reviews | awk -v q="$1 — " '{ i = index($0, q); if (!i) exit; split(substr($0, i), a, /(✅|✖️|❔|➖)/); sub(/ +$/, "", a[1]); print a[1] }'
}
cv_adv() { cv_line adversarial; }
cv_card_failing() { fc_under Reviews | gc '^ *✖️'; }
cv_sitrep_failed() {  # [<poker>] -> the sitrep's failed review count over PFC
  fc_in "${1:-$POKER}" sitrep "$PFC" 2>/dev/null \
    | sed -n 's/^reviews: [0-9]* passed, \([0-9]*\) failed, .*/\1/p'
}
cv_judge() {  # -> the judge's adversarial state and its reason, `<state>|<reason>`, at the working head
  fc_lib 'facts_reviews "$2" "$4"' "$(git -C "$RFC" rev-parse wave/01-fixture)" | awk -F'\t' '$1 == "adversarial" { print $3 "|" $5 }'
}
fc_plan "$FC_GOOD
$FC_CV_FAIL"
fc_page --preview
expect_contains "COVERED-0 precondition: the Reviews section renders the adversarial line" "adversarial — " "$(cv_reviews)"
expect_contains "COVERED-0b the control: before any fix lands the adversarial line reads failing" "failing" "$(cv_adv)"
expect_eq "COVERED-0c …the judge reads it failing with no reason yet, and the card's failing lines and the sitrep's failed count agree: one each" \
  "failing||1|1" "$(cv_judge)|$(cv_card_failing)|$(cv_sitrep_failed)"
FC_CV_F="$(s57_commit "$RFC" lib/x.sh 'T4: the fix the adversarial reading asked for')"
fc_published T4 "$FC_CV_F" > "$FC_SEED"
cv_t4_row() {  # <page> -> the page with T4's Tasks row after T2's, dispatched
  fc_after_t2 "$1" '| T4 | 4 | build | fix the x error · born: review | — | 30 | REQ-1 | lib/x.sh | — |'
  printf 'run/v1|ev=dispatch|row=T4|name=implementor|at=\n' >> "$FC_EV"
}
FC_CV_BORN="run/v1|ev=born|row=T4|reason=review S2 on|finding=record/wave-x/adversarial-fail.md#1|at=2026-10-12T12:45:00Z"
for cv_q in evidence structure; do fc_record "$cv_q-2" "$cv_q" piece; done
cv_past() {  # <head> -> a passing evidence and structure reading at <head>: what one reading past a fix registers
  fc_line review "$1" 2026-10-12T14:30:00Z record/wave-x/evidence-2.md evidence w-read pass piece
  fc_line review "$1" 2026-10-12T14:30:00Z record/wave-x/structure-2.md structure w-read pass piece
}
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN" "" cv_t4_row
fc_page --preview
expect_eq "COVERED-1 AC-3.1 the fix landed at the head and no reading came after: the judge reads the question failing, with the reason unconfirmed" \
  "failing|unconfirmed" "$(cv_judge)"
expect_contains "COVERED-1b …the card's adversarial line says the reason in words" "fixes landed after the last reading, and no reviewer has read them" "$(cv_adv)"
expect_absent "COVERED-1c …and never covered (COVERED-1b read the same line)" "covered" "$(cv_adv)"
expect_eq "COVERED-1d …the failed reading keeps the fail mark; the evidence pass beside it, read before the fix landed, loses ✅" "✖️|➖" "$(cv_mark adversarial)|$(cv_mark evidence)"
expect_contains "COVERED-1e AC-33.3 …and its line says it owes one reading of what landed since it passed" "evidence — " "$(cv_reviews)"
expect_contains "COVERED-1f …in those words (COVERED-1e found the line)" "passed, and owes one reading of what landed since" "$(cv_line evidence)"
FC_CV1_CARD="$(cv_card_failing)"; FC_CV1_SR="$(cv_sitrep_failed)"
expect_eq "COVERED-2 the sitrep's failed count over the same fixture agrees with the card: one failing on each" "1|1" "$FC_CV1_CARD|$FC_CV1_SR"
# fails-when: the reason is given when a finding that fails the reading is still open.
cp "$FC_REC/adversarial-fail.md" "$TMPROOT/cv-one.md"
printf 'finding: 2 S2 on lib/x.sh:1 the x reader drops its error too\nshown: 2 bash tests/a.test.sh\n' >> "$FC_REC/adversarial-fail.md"
sed -i '' 's/^findings: 1$/findings: 2/' "$FC_REC/adversarial-fail.md"
expect_eq "COVERED-2b with a second failing finding no fix answers, the question reads failing with no reason (COVERED-1's extractor)" \
  "failing|" "$(cv_judge)"
cp "$TMPROOT/cv-one.md" "$FC_REC/adversarial-fail.md"
# fails-when: a reviewer's `unrun:` note is not drawn, or is drawn with no landing beside it whose suite ran it or whose census lines name its code.
# The passed questions read past the fix, so the card renders over the failing one.
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN
$(cv_past "$FC_CV_F")" "" cv_t4_row
cv_unrun() {  # <note> <census line> -> yes|yes when the finding's note is drawn, and T4's landing beside it
  sed -i '' '/^unrun:/d' "$FC_REC/adversarial-fail.md"; printf 'unrun: 1 %s\n' "$1" >> "$FC_REC/adversarial-fail.md"; printf '%s\n' "$2" > "$RFC/tests/CENSUS.md"
  fc_page; local f; f="$(fc_under Findings | fc_flat) $(fc_flat < "$FC_FACTS" 2>/dev/null)"; printf '%s|%s' "$(fc_has "$f" "not run again: $1")" "$(fc_has "$f" "T4 at ${FC_CV_F:0:8}")"
}
expect_eq "COVERED-5 AC-7.2 a finding's note of code not run again draws beside it the landing whose suite's census lines name that code; a suite named is matched by the landing that ran it; a census naming it only for a suite no landing ran draws the note with no landing" \
  "yes|yes~yes|yes~yes|" "$(cv_unrun lib/x.sh 'a.test.sh | §A | keep | lib/x.sh: the writer | none')~$(cv_unrun a.test.sh 'b.test.sh | §B | keep | lib/y.sh | none')~$(cv_unrun lib/x.sh 'b.test.sh | §B | keep | lib/x.sh | none')"
# fails-when: the person's waiver covers the question on the judge but not on the card or the sitrep, or a sitrep counting by the recorded result is not told apart from one reading the judge.
FC_CV_W="run/v1|ev=waiver|question=adversarial|head=$FC_CV_F|by=$GIT_AUTHOR_NAME|said=ship it|at=2026-10-12T14:20:00Z"
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN
$FC_CV_W" "" cv_t4_row
fc_page --preview
FC_CV3_CARD="$(cv_card_failing)"
expect_eq "COVERED-3 the person's waiver covers it: the judge reads covered, the card draws no fail mark and the sitrep counts none failed" \
  "covered||➖|0|0" "$(cv_judge)|$(cv_mark adversarial)|$FC_CV3_CARD|$(cv_sitrep_failed)"
FC_CVM="$TMPROOT/cv-mut"
fc_copy "$FC_CVM"
sed 's/if \[ "\$jrc" -ne 2 \]; then/if false; then/' "$BIONIC_HOOKS_DIR/poker/sitrep.sh" > "$FC_CVM/hooks/poker/sitrep.sh"
expect_eq "COVERED-3a the plant changed the copy's sitrep (it reads the one reader today)" "1" \
  "$(cmp -s "$BIONIC_HOOKS_DIR/poker/sitrep.sh" "$FC_CVM/hooks/poker/sitrep.sh" && echo 0 || echo 1)"
expect_eq "COVERED-3b …and the planted sitrep counts the waived review failed while the card reads none: the readers diverge" "0|1" \
  "$FC_CV3_CARD|$(cv_sitrep_failed "$FC_CVM/hooks/session-poker.sh")"
# fails-when: the release card is approved while a fix landed past a question that passed is unread, or it stays
# refused once one reading past the last fix covers it.
fc_page
expect_eq "COVERED-7 AC-33.3 every question passed or waived and one fix landed past the passes: the card is refused as early (exit 0), and no page is recorded at that head" \
  "0|yes|" "$FC_RC|$(fc_has "$FC_ERR" "CARD-EARLY — ")|$(fc_has "$(fc_pages)" "release-approval-${FC_CV_F:0:8}")"
expect_contains "COVERED-7b …naming a question unread at the fix's head" "unregistered at ${FC_CV_F:0:8}" "$FC_ERR"
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN
$FC_CV_W
$(cv_past "$FC_CV_F")" "" cv_t4_row
expect_eq "COVERED-7c one piece reading of each past the fix covers it: every question, its whole lines too, reads covered at the head" \
  "covered" "$(fc_lib 'facts_reviews "$2" "$4"' "$FC_CV_F" | cut -f3 | sort -u | paste -sd, -)"
fc_page
expect_eq "COVERED-7d …and the card renders (exit 0), its page recorded at that head" "0|yes" "$FC_RC|$(fc_has "$(fc_pages)" "release-approval-${FC_CV_F:0:8}")"
[ "$FC_RC" = 0 ] || printf '      the card said: %s\n' "$FC_ERR"
fc_reset
rm -f "$FC_SEED" "$FC_REC"/release-approval-*.md "$FC_REC/adversarial-fail.md" "$RFC/tests/CENSUS.md"
printf 'question: adversarial\nresult: flag\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S3 off lib/x.sh:1 a name could be plainer\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_C:0:10}" > "$FC_REC/adversarial-flag.md"
fc_plan "$FC_GOOD
$(fc_line review "$FC_C" 2026-10-12T12:30:00Z record/wave-x/adversarial-flag.md adversarial w-read flag piece)"
fc_page --preview; FC_CV_NEW="$(bash "$FC_READER" "$PFC" reviews | /usr/bin/grep 'question=adversarial' | tail -1)"
expect_eq "COVERED-4 the reader's newest adversarial reading a flag, the card renders, says its result and draws no pass mark; evidence keeps ✅" \
  "0|result=flag|result flag|➖|✅" "$FC_RC|$(printf '%s' "$FC_CV_NEW" | /usr/bin/grep -o 'result=[a-z]*')|$(cv_adv | /usr/bin/grep -o 'result flag')|$(cv_mark adversarial)|$(cv_mark evidence)"
fc_unpage "$FC_REC/adversarial-flag.md"
# fails-when: a merge of release paths with a promoted design leaves a review question uncovered, or a path outside both lists rides it.
cv_merge() {  # <path>... -> a merge past R whose side commit adds each <path>, a passing check at it, every question's state there
  local p s; git -C "$RFC" checkout -q --detach "$FC_R"
  for p in "$@"; do s="$(s57_commit "$RFC" "$p" "T3: $p")"; done
  git -C "$RFC" checkout -q wave/01-fixture && fc_reset && git -C "$RFC" merge -q --no-ff -m 'the release merge' "$s" >/dev/null 2>&1
  fc_plan "$FC_GOOD
$(fc_line check "$(git -C "$RFC" rev-parse HEAD)" 2026-10-12T14:30:00Z record/wave-x/release-check.log)"
  fc_lib 'facts_reviews "$2" "$4"' "$(git -C "$RFC" rev-parse HEAD)" | cut -f3 | sort -u | paste -sd, -
}
expect_eq "COVERED-6 (cv5) every review question holds at the merge of plugin.json and a promoted design" "covered" "$(cv_merge payload/.claude-plugin/plugin.json docs/designs/x.md)"
expect_eq "COVERED-6b (cv5b) …and a question reads uncovered when one path outside both lists rides the merge" "uncovered" "$(cv_merge payload/.claude-plugin/plugin.json docs/designs/x.md payload/scripts/lib/x.sh)"
fc_reset

section "§WAIVE-CLOSED: the release approval asks the judge for a waiver's ask: a question it reads covered puts no waiver decision, and its ask closes"
# fails-when: the card's loop puts a waiver decision for every open waive ask whatever the judge reads, so a question whose newest reading passed at the head still asks to be waived and its ask stays open.
printf 'question: structure\nresult: fail\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/x.sh:1 the x writer sizes the page twice\nshown: 1 cat lib/x.sh\nsentence: 1 the page is sized twice\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_C:0:10}" > "$FC_REC/structure-fail.md"
WC_FAIL="$(fc_line review "$FC_C" 2026-10-12T12:30:00Z record/wave-x/structure-fail.md structure w-read fail piece)"
fc_record structure-pass structure piece
WC_PASS="$(fc_line review "$FC_C" 2026-10-12T12:40:00Z record/wave-x/structure-pass.md structure w-read pass piece)"
wc_ask() { fc_on_log owed_open waive:structure "waiver: structure" "proof-add: the structure review failed" >/dev/null; }
wc_draw() {  # <events> -> `<waive:structure decisions on the page>|<waive:structure asks open after the draw>`
  fc_plan "$1"; wc_ask
  local o; o="$(fc_owed | gc -x waive:structure)"; fc_page
  printf '%s|%s|%s' "$o" "$(fc_keys | gc -x waive:structure)" "$(fc_owed | gc -x waive:structure)"
}
expect_eq "WC-1 the control: with the failed reading newest, the ask is open, the card puts its waiver decision and the ask stays open" \
  "1|1|1" "$(wc_draw "$FC_GOOD
$WC_FAIL")"
expect_eq "WC-2 AC-28.1 a passing reading after it at the head: the open ask gets no waiver decision on the card (WC-1's extractor), and no such ask is open after it" \
  "1|0|0" "$(wc_draw "$FC_GOOD
$WC_FAIL
$WC_PASS")"
fc_unpage "$FC_REC/structure-fail.md" "$FC_REC/structure-pass.md"

section "§BOTTOM-FAILED: a question whose last reading failed is named on the bottom line with what answers it, its unread fixes are said in words, and its readings and passes of the loop are counted"
# fails-when: the bottom line says every check holds while a question's last reading failed, or leaves the question out; the
# Reviews line gives a code word where fixes landed and no reviewer has read them; a question read three times shows no count.
. "$(dirname "$0")/lib/fixed-reading.sh"
bf_bottom() { fc_under 'Bottom line' | fc_flat; }
bf_ask() { fc_on_log owed_open waive:adversarial "waiver: adversarial" "proof-add: the adversarial review failed" >/dev/null; }
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 1 > "$FC_REC/bf-fail.md"
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 1 > "$FC_REC/bf-fail-2.md"
BF_FAIL="$(fr_proof "$FC_C" record/wave-x/bf-fail.md adversarial fail piece 2026-10-12T12:30:00Z)"
BF_SAID="adversarial review did not pass; a confirming read, or your waiver"
fc_good; BF_B0="$(bf_bottom)"
expect_eq "BF-0 the control: every reading passed, so the bottom line says every check holds and names no review" "0|yes|" \
  "$FC_RC|$(fc_has "$BF_B0" "every check holds at")|$(fc_has "$BF_B0" "did not pass")"
expect_eq "BF-0b AC-4.3 …and every question read shows its count: adversarial, passed piece and whole, 2 readings; evidence, read once, 1" "yes|yes" \
  "$(fc_has "$(cv_line adversarial)" "adversarial — 2 readings, no loop; ")|$(fc_has "$(cv_line evidence)" "evidence — 1 reading, no loop; ")"
BF_F="$(s57_commit "$RFC" lib/x.sh 'T4: the fix the adversarial reading asked for')"
fr_landed T4 "$BF_F" 40 > "$FC_SEED"
fc_plan "$FC_GOOD
$BF_FAIL
$(fr_born T4 record/wave-x/bf-fail.md#1 2026-10-12T12:45:00Z)" "" cv_t4_row
fc_page --preview; BF_B1="$(bf_bottom)"
expect_eq "BF-1 precondition: the fix landed and no reading came after, so the judge reads the question failing, unconfirmed" \
  "0|failing|unconfirmed" "$FC_RC|$(cv_judge)"
expect_eq "BF-2 AC-4.1 the bottom line names the question, says it did not pass and what answers it, and no longer says every check holds" \
  "yes|yes|" "$(fc_has "$BF_B1" "$BF_SAID")|$(fc_has "$BF_B1" "answers it.")|$(fc_has "$BF_B1" "every check holds")"
expect_contains "BF-3 AC-4.2 the question's Reviews line says in words that fixes landed and no reviewer has read them" \
  "fixes landed after the last reading, and no reviewer has read them" "$(cv_adv)"
expect_contains "BF-3b AC-4.3 …and counts its three readings, the piece and whole passes and the fail, and no pass of the loop" \
  "3 readings, no loop" "$(cv_adv)"
fc_plan "$FC_GOOD
$BF_FAIL
$(fr_born T4 record/wave-x/bf-fail.md#1 2026-10-12T12:45:00Z)
$(cv_past "$BF_F")" "" cv_t4_row
bf_ask; fc_page; BF_N="$(fc_decision "The adversarial review" | sed -n '1s/^\([0-9]*\)\. .*/\1/p')"
expect_eq "BF-4 drawn for real with the waiver's ask open, the bottom line names the decision that waives it" \
  "0|yes|yes" "$FC_RC|${BF_N:+yes}|$(fc_has "$(bf_bottom)" "your waiver (decision $BF_N), answers it.")"
rm -f "$FC_SEED"; fc_reset
fc_plan "$FC_GOOD
$BF_FAIL
$(fr_proof "$FC_C" record/wave-x/bf-fail-2.md adversarial fail piece 2026-10-12T12:50:00Z)
$(fr_diagnosis dg1 adversarial 1792000500 2026-10-12T12:55:00Z)" '/adversarial-whole\.md/d'
fc_page --preview
expect_contains "BF-5 AC-4.3 three readings, a pass and two fails, and one diagnosis of one question: its line counts both" "3 readings, 1 pass of the loop" "$(cv_adv)"
expect_contains "BF-5b …and the bottom line still names it" "$BF_SAID" "$(bf_bottom)"
# fails-when: code in hooks or payload/scripts spells the review questions, so one added to PROOF_QUESTIONS goes unwalked.
# A person's text may name them; lib/proof.sh, the home, is the search's positive control.
BF_Q="$(cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -rlE '(^|[^<A-Za-z])(checks-)?evidence[ |](checks-)?adversarial[ |](checks-)?structure' hooks payload/scripts | tr '\n' ' ')"
expect_eq "BF-6 hooks and payload/scripts walk and test the review questions only through lib/proof.sh's one list" "payload/scripts/lib/proof.sh " "$BF_Q"
fc_unpage "$FC_REC/bf-fail.md" "$FC_REC/bf-fail-2.md"

section "§TASK: a run with no release row is asked the release approval at the advance to 8 and at the close, and its card asks what the gate owes"
# fails-when: current 8 or the close admits the run with its card unanswered, or refuses after the typed reply; or the card's owed rows differ from the gate's, or no renewal is put where a fix landed past the approved head.
fc_task() {  # <page> -> the page as a task-scale run at rigor FC_RIGOR
  sed -e "s/^rigor: double$/rigor: $FC_RIGOR/" -e 's/^scale: wave$/scale: task\nregression: no/' -e '/^release: /d' \
    -e 's/^| T2 | 7 | doc .*$/| T2 | 5 | verify | the walk | T1 | 10 | REQ-1 | .bionic\/docs\/record\/wave-x\/walk.md | — |\n| T4 | 6 | review | the critic · questions: evidence,adversarial,structure | T1 | 15 | REQ-1 | .bionic\/docs\/record\/wave-x\/critic.md | — |/' \
    -e 's/^\(| T3 | 8 | integrate | merge into main | \)approval:merge |/\1T2, T4 |/' -e 's/^| — | AC-1\.1 | T1 |/| — | AC-1.1 | T4 |/' \
    "$1" > "$1.n" && mv "$1.n" "$1" && fc_owed_now "$1"
  [ "$FC_RIGOR" = double ] || { sed 's/|auditor=CONFIRMED|/|/' "$FC_EV" > "$FC_EV.n" && mv "$FC_EV.n" "$FC_EV"; }
  printf 'run/v1|ev=%s|at=\n' 'dispatch|row=T4|name=critic' 'proof|ac=AC-1.2|evidence=record/generic-evidence.md' >> "$FC_EV"
}
fc_task_plan() {  # <rigor> -> PFC: the task-scale run at <rigor>
  local q; FC_RIGOR="$1"
  fc_plan "$(for q in evidence adversarial structure; do fc_line review "$FC_C" 2026-10-12T12:00:00Z "record/wave-x/$q.md" "$q" w-read "$([ "$q" = evidence ] && echo flag || echo pass)" whole; done)" "" fc_task
}
fc_owes() {  # -> the card's owed rows|the rows the gate's two asks at 8 name
  printf '%s|' "$(fc_keys | sed -n 's/^row://p' | sort | paste -sd' ' -)"
  bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/proof.sh" && . "$1/walls.sh" && PLAN="$2" && { matrix_unruled "$2" 8 "$3"; matrix_load "$2" "$3" &&
    matrix_table_rows | while IFS=$'"'"'\037'"'"' read -r a t s e u c w; do ! matrix_row_awaits "$t" "$s" "$u" "$c" "$w" || echo "$a"; done; } | sort -u | paste -sd" " -' _ "$FC_LIB" "$PFC" "$FC_R" 2>/dev/null
}
fc_close() { fc_in "${FC_READER%/*}/close-out.sh" "$PFC" check 2>/dev/null | /usr/bin/grep -m1 '^facts: '; }
fc_task_plan double; fc_page; FC_TD="$(fc_owes)"
fc_task_plan single
expect_eq "TASK-0 precondition: the page has an integrate row, no documents or test row, and is at single rigor" "1|0|single" \
  "$(gc '| integrate |' "$PFC")|$(gc -E '\| (doc|test) \|' "$PFC")|$(sed -n 's/^rigor: //p' "$PFC")"
fc_page
expect_eq "TASK-1 the card is drawn (exit 0) and puts the release approval" "0|yes" "$FC_RC|$(fc_keys | grep -qx approve:release && echo yes)"
expect_eq "TASK-2 its owed rows are the gate's: at single the person's check alone, at double the auditor's row too" "AC-1.1|AC-1.1|AC-1.1 AC-1.2|AC-1.1 AC-1.2" "$(fc_owes)|$FC_TD"
expect_contains "TASK-2b …and at single the row the evidence review did not confirm reads proved" "acceptance — 1 of 2 criteria proved; 1 awaiting your confirmation" "$(fc_under Tests)"
fc_c8
expect_eq "TASK-3 with the card unanswered, current 8 --check refuses (exit 0: would refuse), naming the row awaiting its person" "1|yes" "$(ck_ans)|$(fc_has "$OUT" 'AC-1.1 awaits its person')"
expect_contains "TASK-4 …and the close refuses on it" "facts: WOULD REFUSE — no approved: release line names a head" "$(fc_close)"
fc_typed "$FC_WD"; fc_reply; FC_TR="$RC|$(fc_appr release | grep -c "|head=$FC_R|")"
fc_c8
expect_eq "TASK-5 the person's typed reply approves the release at the head (exit 0), and current 8 --check is admitted" "0|1|0" "$FC_TR|$(ck_ans)"
expect_eq "TASK-6 …and the close reads every fact holding" "facts: every fact the run owes holds at $FC_R" "$(fc_close)"
FC_TF="$(s57_commit "$RFC" lib/x.sh 'T5: a fix past the approval')"
printf 'question: adversarial\nresult: fail\nscope: whole\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/x.sh:1 the value is lost\nsentence: 1 the value you saved is lost\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_TF:0:10}" > "$FC_REC/adversarial-fail.md"
fc_plan "run/v1|ev=approval|key=release|by=$GIT_AUTHOR_NAME|head=$FC_R|said=$FC_WD|at=2026-10-12T14:00:00Z
$(for q in evidence adversarial structure; do fc_line review "$FC_TF" 2026-10-12T15:00:00Z "record/wave-x/$q$([ "$q" != adversarial ] || echo -fail).md" "$q" w-read "$([ "$q" = adversarial ] && echo fail || echo pass)" whole; done)" "" fc_task
fc_page; FC_TK="$FC_RC|$(gc '|key=approve:release|' "$FC_REC/release-approval-${FC_TF:0:8}.md" 2>/dev/null)"
fc_c8
expect_eq "TASK-7 a fix past the approved head, its review failing: current 8 refuses on the review alone (exit 0: would refuse), and the card drawn there puts the release again (exit 0)" \
  "1|1|0|0|1" "$(ck_ans)|$(printf '%s\n' "$OUT" | gc '^review	adversarial	.*failing')|$(printf '%s\n' "$OUT" | gc 'approved for release')|$FC_TK"
expect_contains "TASK-8 …with no reply the close refuses, naming both heads" "the working head ${FC_TF:0:12} is not the head the user approved for release, ${FC_R:0:12}" "$(fc_close)"
fc_typed "$FC_WD"; fc_reply; FC_TR="$RC|$(fc_appr release | grep -c "|head=$FC_TF|")"; fc_c8
expect_eq "TASK-9 the typed reply renews the approval at the fix's head (exit 0); current 8 --check and the close pass" \
  "0|1|0|facts: every fact the run owes holds at $FC_TF" "$FC_TR|$(ck_ans)|$(fc_close)"
fc_reset
fc_retype; fc_unpage "$FC_REC/adversarial-fail.md"

section "§AGREE: the card owes the gate's settles, and current 8 --check advances exactly when none is owed"
# fails-when: a waived row reads as awaiting, or the card works the rows out beside the gate's answer.
ag_t4() { sed 's/^| — | AC-1\.1 | T1 |/| — | AC-1.1 | T4 |/' "$1" > "$1.n" && mv "$1.n" "$1"; }
AG_W="run/v1|ev=waiver|ac=AC-1.1|head=$FC_R|by=$GIT_AUTHOR_NAME|why=w|at=2026-10-12T14:10:00Z"
AG_A="run/v1|ev=approval|key=release|by=$GIT_AUTHOR_NAME|head=$FC_R|said=$FC_WD|at=2026-10-12T14:20:00Z"
ag() { fc_plan "$1" "" "${2:-}"; ag_read; }
ag_read() {  # -> AG: the card's row and waive items|the gate's settles|the advance's answer
  fc_page
  AG="$(fc_keys | /usr/bin/grep -E '^(row|waive):' | sort | paste -sd' ' -)|$( fc_in "$CARD" early "$PFC" 2>/dev/null | sed -n 's/^settles: //p' | sort | paste -sd' ' -)"
  fc_c8; AG="$AG|$(ck_ans)"
}
ag "$FC_GOOD
$AG_W
$AG_A" ag_t4
expect_eq "AGREE-A1 a waived tier-4 row: nothing owed, the advance admitted" "||0" "$AG"
expect_contains "AGREE-A1b …drawn waived" "acceptance — 0 of 2 criteria proved; 1 waived by you, 1 owed by the close" "$(fc_tests)"
ag "$FC_GOOD"
expect_eq "AGREE-A2 unapproved: the card's own question is the one settle, owed by neither; the advance refuses" \
  "|approve:release|1|yes" "$AG|$(fc_keys | /usr/bin/grep -qx approve:release && echo yes)"
ag "$FC_GOOD
$AG_A"
expect_eq "AGREE-A2b …approved: nothing owed, the advance admitted" "||0" "$AG"
ag "$FC_GOOD
$AG_A" ag_t4
expect_eq "AGREE-A3 one row owed by both; the advance refuses" "row:AC-1.1|row:AC-1.1|1" "$AG"
fc_record ag-fail adversarial whole $'finding: 1 S2 on lib/x.sh:1 the value is lost\nsentence: 1 the value you saved is lost'; sed -i.b 's/^result: pass/result: fail/' "$FC_REC/ag-fail.md"
ag "$FC_GOOD
$AG_W
$AG_A
$(fc_line review "$FC_C" 2026-10-12T15:00:00Z record/wave-x/ag-fail.md adversarial w-read fail whole)" ag_t4
expect_eq "AGREE-A4 a failing review beside a waived row: the same items; the advance refuses" \
  "waive:adversarial|waive:adversarial|1" "$AG"
ra_adv() {  # [<poker>] -> RA: the ledger before|current 8's exit|the ledger after, over a run owing a row ruling and a failing review
  fc_plan "$FC_GOOD
$AG_A
$(fc_line review "$FC_C" 2026-10-12T15:00:00Z record/wave-x/ag-fail.md adversarial w-read fail whole)" "" ag_t4
  bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_open approve:merge "approval: merge" planted' _ "$FC_LIB" "$RFC" "$SID" >/dev/null 2>&1
  RA="$(fc_owed | sort | paste -sd' ' -)"; local p="$POKER"; POKER="${1:-$POKER}"; poke "$RFC" current 8; POKER="$p"
  RA="$RA|$RC|$(fc_owed | sort | paste -sd' ' -)"
}
ra_adv
expect_eq "st9 precondition: current 8 refuses on the failing review and on AC-1.1" "yes|yes" \
  "$(fc_has "$OUT" "$(printf 'review\tadversarial\t')")|$(fc_has "$OUT" 'AC-1.1')"
expect_eq "(st9) a refused advance leaves the ledger as it was" "approve:merge|1|approve:merge" "$RA"
cp "$FC_LIB/proof.sh" "$IP_M/payload/scripts/lib/proof.sh"
awk '/^cur8_owed_waivers\(\)/ { w = 1 } w && /^  \[ "\$#" -ge 2 \] \|\| return 0$/ { print; print "  for k in $2; do OWED_ROOT=\"$PV_REPO\" owed_open \"row:$k\" \"row: $k\" x >/dev/null 2>&1; done"; w = 0; n++; next }
  { print } END { print n + 0 > "/dev/stderr" }' "$BIONIC_HOOKS_DIR/poker/judge.sh" > "$IP_M/hooks/poker/judge.sh" 2> "$TMPROOT/ra-mut.n"
ra_adv "$IP_M/hooks/session-poker.sh"
expect_eq "st9-mut the judge's copy opening each unruled row's ask adds one line and parses; its advance still refuses and opens row:AC-1.1, so st9 reads red" \
  "1 0|approve:merge|1|approve:merge row:AC-1.1" "$(cat "$TMPROOT/ra-mut.n") $(bash -n "$IP_M/hooks/poker/judge.sh"; echo "$?")|$RA"
AG_S="$AG_A
$(for q in evidence adversarial structure; do fc_line review "$FC_C" 2026-10-12T12:00:00Z "record/wave-x/$q.md" "$q" w-read pass whole; done)"
FC_RIGOR=single; ag "$AG_S" fc_task
expect_eq "AGREE-A5 single rigor, a row awaiting its person: owed by both; the advance refuses" "row:AC-1.1|row:AC-1.1|1" "$AG"
ag_rounds() { fc_on_log owed_rounds "row:AC-1\.1" "$PFC" "$RFC" | cut -f2,3 | paste -sd' ' -; }
fc_page; AG_N="$(ag_rounds)"
fc_typed "$FC_WD"; fc_reply; AG_R="$RC"
expect_eq "AGREE-A5a (st9b) the card's acting render opens the row: ask it puts, one round over two renders, and the reply closes it" \
  "1	open|1	closed" "$AG_N|$(ag_rounds)"
fc_unpage; ag_read
expect_eq "AGREE-A5b …confirmed by the reply (exit 0): nothing owed, the advance admitted" "0|||0" "$AG_R|$AG"
ag_c() { fc_ap AC-1.1; AG_C="$AG_C|$RC|$(fc_appr AC-1.1 | grep -c .)"; }
ag_confirm() { fc_on_log owed_answers_of "row:AC-1.1" "$PFC" "$RFC" | grep ' confirm$'; }
fc_unpage; fc_plan "$AG_S" "" fc_task; AG_C=; ag_c; fc_page; fc_typed_id "$(ag_confirm)" 60000000-0000-4000-8000-000000000003; ag_c
expect_eq "AGREE-A5c a confirmation is refused with no ask open, and taken once the card opens row:AC-1.1, closing it" "|1|0|0|1|1	closed" "$AG_C|$(ag_rounds)"
fc_retype; fc_unpage "$FC_REC"/ag-fail.md*

section "§SENTENCE: a carry holds its sentence: stated before the card, drawn on it, carried by the reply's move, refused at the card when missing"
# fails-when: the card renders over a carry with no sentence, or puts its approval first; the reply drops a decision from the move; or the Known limits refuse after the one reply.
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

finish
