#!/bin/bash
# tests/release-approval-2.test.sh — release approval, part 2: the merge's proof, and the release approval refused on a version no whole run proves.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/notify-channel.sh"
. "$(dirname "$0")/release-approval.prelude.sh"

fc_dec() { fc_table | /usr/bin/grep -F "|key=approve:$1|" | sed -n 's/^release-approval\/v1|dec=\([0-9]*\)|.*/\1/p'; }  # <name> -> its decision's number
# ck_ans -> the checked advance's answer from RC and OUT: 0 advance, 1 refuse, x<exit> a check that exited non-zero.
ck_ans() {
  case "$RC:$(printf '%s\n' "$OUT" | awk 'index($0, "--check: would advance") { print "advance"; exit }
      index($0, "--check: would refuse") { print "refuse"; exit }')" in
    0:advance) printf 0 ;; 0:refuse) printf 1 ;; *) printf 'x%s' "$RC" ;;
  esac
}
fc_c8() { poke "$RFC" current 8 --check; }
fc_mu() { fc_lib 'proof_merge_ask "$2" "$3" "$4"; echo "rc=$?"' "$1" | paste -sd'|' -; }  # <head> -> its line, then rc=
fc_fj() { fc_lib 'proof_stands "$2" "$3" "$4"' "$FC_R" | cut -f1,4; }  # -> the one judge's state at FC_R and its detail
fc_regline() { printf '%s\n' "$OUT" | /usr/bin/grep -E '^regression	'; }
cv_reviews() { fc_under Reviews | fc_flat; }
cv_line() { fc_facts review | awk -v q="$1 — " '(i = index($0, q)) { print substr($0, i); exit }'; }  # <question> -> its review fact from its name
cv_adv() { cv_line adversarial; }
cv_judge() {  # -> the judge's adversarial state and its reason, `<state>|<reason>`, at the working head
  fc_lib 'facts_reviews "$2" "$4"' "$(git -C "$RFC" rev-parse wave/01-fixture)" | awk -F'\t' '$1 == "adversarial" { print $3 "|" $5 }'
}
cv_t4_row() {  # <page> -> the page with T4's Tasks row after T2's, dispatched
  fc_after_t2 "$1" '| T4 | 4 | build | fix the x error · born: review | — | 30 | REQ-1 | lib/x.sh | — |'
  printf 'run/v1|ev=dispatch|row=T4|name=implementor|at=\n' >> "$FC_EV"
}
cv_past() {  # <head> -> a passing evidence and structure reading at <head>, their records written: what one reading past a fix registers
  local q; for q in evidence structure; do fc_record "$q-2" "$q" piece
    fc_line review "$1" 2026-10-12T14:30:00Z "record/wave-x/$q-2.md" "$q" w-read pass piece; done
}
fc_task() {  # <page> -> the page as a task-scale run at rigor FC_RIGOR
  sed -e "s/^rigor: double$/rigor: $FC_RIGOR/" -e 's/^scale: wave$/scale: task\nregression: no/' -e '/^release: /d' \
    -e 's/^| T2 | 7 | doc .*$/| T2 | 5 | verify | the walk | T1 | 10 | REQ-1 | .bionic\/docs\/record\/wave-x\/walk.md | — |\n| T4 | 6 | review | the critic · questions: evidence,adversarial,structure | T1 | 15 | REQ-1 | .bionic\/docs\/record\/wave-x\/critic.md | — |/' \
    -e 's/^\(| T3 | 8 | integrate | merge into main | \)approval:merge |/\1T2, T4 |/' -e 's/^| — | AC-1\.1 | T1 |/| — | AC-1.1 | T4 |/' \
    "$1" > "$1.n" && mv "$1.n" "$1" && fc_owed_now "$1"
  [ "$FC_RIGOR" = double ] || { sed 's/|auditor=CONFIRMED|/|/' "$FC_EV" > "$FC_EV.n" && mv "$FC_EV.n" "$FC_EV"; }
  printf 'run/v1|ev=%s|at=\n' 'dispatch|row=T4|name=critic' 'proof|ac=AC-1.2|evidence=record/generic-evidence.md' >> "$FC_EV"
}

section "§JUDGE: the Tests block prints the full pass's state and the head's proof, and the release is asked and approved only on a proven version, never on an uncovered or owed one"
# fails-when: the page reads covered or green over a whole run behind the head, names a suite still owed, or leaves landings uncounted;
# a merge decision apart from the release is put; the page asks, or approve takes, the release on a version no whole run proves; or `current 8 --check` passes before it is proven, or refuses after.
git -C "$RFC" reset -q --hard "$FC_F6"
fc_published T6 "$FC_F6" > "$FC_SEED"
fc_judge_plan() {  # <floor's owed suites> -> PFC: the whole run at C left <suites> red
  fc_plan "$(fc_floor "$FC_C" "$1")
$(fc_reads "$FC_C")
run/v1|ev=born|row=T6|reason=review S3 off|finding=record/wave-x/adversarial.md#1|at=2026-10-12T12:45:00Z" "" fc_t6_row
}
fc_judge_plan a.test.sh
expect_eq "JUDGE-00 precondition: the page stands at 15 with no State, and T6's row and landing are the run's" \
  "15|0|state=landed|commit=$FC_F6" "$(sed -n 's/^canonical_sdlc_version: //p' "$PFC")|$(gc '^## SDLC State' "$PFC")|$(bash "$FC_READER" "$PFC" status T6 | /usr/bin/grep -E '^(state|commit)=' | paste -sd'|' -)"
fc_page --preview
expect_contains "JUDGE-0 precondition: the Tests section renders the whole-suite line" "whole suite: " "$(fc_under Tests)"
expect_contains "JUDGE-1 a red the whole run left and a later landing green on it: a landing's green closes no whole run's red, so the run in the head's place reads red, its red not since" "✖️ whole suite: no whole run at ${FC_F6:0:8}: in its place ?/? at ${FC_C:0:8}, 2 landings since; red there: a.test.sh not since" "$(fc_tests)"
expect_eq "JUDGE-1b …and the line says not since, never green since" "1|0" "$(fc_under Tests | fc_flat | gc 'not since')|$(fc_under Tests | fc_flat | gc 'green since')"
expect_eq "JUDGE-1c …and the release is the one approval the merge asks: no merge decision apart from it" "yes|" \
  "$(fc_has "$(fc_decisions | fc_flat)" 'Release 1.0.0')|$(fc_has "$(fc_decisions | fc_flat)" 'Merge without')"
fc_reset
rm -f "$FC_SEED"
fc_plan "$(fc_floor "$FC_C" a.test.sh)
$(fc_reads "$FC_C")"
fc_page --preview
expect_contains "JUDGE-2 the control: no landing greened it, the page marks the run in the head's place red, its red not since, one landing since" "✖️ whole suite: no whole run at ${FC_R:0:8}: in its place ?/? at ${FC_C:0:8}, 1 landing since; red there: a.test.sh not since" "$(fc_tests)"
expect_contains "JUDGE-2b …names the suite the whole run left red, and its exit" "needs: the pass — a fix row for a.test.sh, then the follower's green run of a version past it" "$(fc_tests)"
expect_absent "JUDGE-2c …and does not read covered" "covered" "$(fc_tests)"
expect_contains "JUDGE-2d …and the page puts its decisions, the release among them" "Release 1.0.0" "$(fc_decisions | fc_flat)"
fc_unpage
# fails-when: the printer reads green only at the pass's own head, so the page asks the merge at a docs head.
ck_said() { [ "$(ck_ans)" = 0 ] || printf '      current 8 --check said: %s\n' "$(printf '%s\n' "$OUT" | tail -4)"; }
fc_plan "$FC_GOOD"
FC_J4="$(s57_commit "$RFC" README.md 'prose past the whole run')"
fc_page; FC_J4T="$(/usr/bin/grep '^release-approval/v1|dec=' "$FC_REC/release-approval-${FC_J4:0:8}.md" 2>/dev/null)"
expect_eq "JUDGE-4 precondition: one docs commit past the whole run, the page renders (exit 0) and its table holds the release approval" "0|yes" "$FC_RC|$(fc_has "$FC_J4T" '|key=approve:release|')"
expect_contains "JUDGE-4b the Tests line sets the whole run in the head's place, marked green, the landing since counted" "✅ whole suite: no whole run at ${FC_J4:0:8}: in its place ?/? at ${FC_R:0:8}, 1 landing since" "$(fc_tests)"
FC_J4M="$(fc_mu "$FC_J4")"; fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"
expect_eq "JUDGE-4d …proof_merge_ask exits 1 at that head, printing nothing; over a whole run at B it asks at the code head C, naming the commit no run proved and T1, whose landing the log holds" "rc=1|1 of 1 landing not covered since green at ${FC_B:0:8}: ${FC_C:0:8}; commit ${FC_C:0:12} (row T1) is not proved: it changes code past the last whole run|rc=0" "$FC_J4M|$(fc_mu "$FC_C")"
fc_plan "$FC_GOOD"; fc_page
fc_approved; FC_J4_REPLY="$RC"
fc_c8
expect_eq "JUDGE-4e …the release approved there, as release records it (exit 0), current 8 --check is admitted (exit 0)" "0|1|0" "$FC_J4_REPLY|$(fc_nrel)|$(ck_ans)"
ck_said
fc_reset; fc_unpage
fc_published T1 "$FC_C" > "$FC_SEED"
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"
fc_page
FC_J3N="$(fc_dec release)"
fc_c8
FC_J3_PRE="$RC|$OUT"
expect_eq "JUDGE-3 precondition: the head is past the whole run, the page renders (exit 0), its table holds no release approval and it says the release is not asked" "0||yes" "$FC_RC|$FC_J3N|$(fc_has "$(fc_out fc_flat)" 'is not asked: the version')"
expect_contains "JUDGE-3b …current 8 --check refuses before any reply, naming the follower as the exit" "needs: the follower — " "$FC_J3_PRE"
fc_release
expect_eq "JUDGE-3d release on that head is refused (exit 1), writing no release line and naming the follower" "1||yes" "$RC|$(fc_appr release)|$(fc_has "$OUT" 'only on a proven version')"
fc_c8
expect_eq "JUDGE-3e …and current 8 --check still refuses (exit 0: would refuse), on the regression alone" "1|1" "$(ck_ans)|$(printf '%s\n' "$OUT" | gc -E '^regression	unproved	')"
expect_contains "JUDGE-3f …naming the next step" "the next tick starts it" "$OUT"
fc_plan "$FC_GOOD"; fc_page
FC_J3N="$(fc_dec release)"
FC_J3A="$(fc_owed | /usr/bin/grep -cx 'approve:release')"
fc_release
expect_eq "JUDGE-3g a whole run at the working head proves it: the page asks the release, and release is not refused on the version: it goes on to the push, which ends at the missing remote (exit 4)" "yes|1|4|yes" "$([ -n "$FC_J3N" ] && echo yes)|$FC_J3A|$RC|$(fc_has "$OUT" 'no remote named origin')"
fc_approved
fc_c8
expect_eq "JUDGE-3j …after which current 8 --check passes (exit 0)" "0" "$(ck_ans)"
ck_said
s57_commit "$RFC" README.md 'prose past the approval' >/dev/null
fc_c8
expect_eq "JUDGE-3k the head moves past it by prose: the release still holds and current 8 --check still passes" "0" "$(ck_ans)"
fc_reset
fc_unpage
# fails-when: the Tests block filters the record's runs to the planned ones, so the unplanned run or the merged one is
# absent; or it drops the landings since the last whole run.
fc_run() { printf 'run/v1|ev=run|log=record/wave-x/%s.log|head=%s|dirty=0|rc=0|sha256=0|starter=orchestrator|%s|at=2026-10-12T10:%s:00Z\n' "$@"; }  # <log> <head> <answer fields> <minute>
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")
$(fc_run point-T5 "$FC_B" answers=T5 10)
$(fc_run unplanned "$FC_B" 'answers=unplanned|reason=a shared file changed' 20)
$(fc_run merged "$FC_B" 'answers=T9,T10|why=one run serves both' 30)"
fc_page; FC_J5="$(fc_facts regression | fc_flat)"; FC_J5R="$(fc_facts run | fc_flat)"
expect_eq "JUDGE-5 AC-4.5 AC-9.1 the record names each run with its head and what it answered, the reason or the why, one fact a run, and the landings since in one more, with no suite list" \
  "0|yes|yes|yes|3|yes||" "$FC_RC|$(fc_has "$FC_J5R" "run ${FC_B:0:8} rc=0 answers=T5")|$(fc_has "$FC_J5R" "answers=unplanned reason=a shared file changed")|$(fc_has "$FC_J5R" "answers=T9,T10 why=one run serves both")|$(fc_facts run | gc -c ' answers=')|$(fc_has "$FC_J5" "2 landings since the whole run: 1 of code, 1 prose or release")|$(fc_has "$FC_J5" "suites=")|$(fc_has "$FC_J5" "answers=T5")"

fc_judged() { fc_fj | cut -f1; }
rm -f "$FC_SEED"
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"
expect_eq "WORD-0 precondition: with no run recorded for T1's code commit, the judge reads the head uncovered" "uncovered" "$(fc_judged)"
fc_page
FC_WDN="$(fc_dec release)"
expect_eq "WORD-1 at an uncovered head the page renders (exit 0) and holds no release approval" "0|" "$FC_RC|$FC_WDN"
fc_c8
expect_eq "WORD-1e …and current 8 --check refuses (exit 0: would refuse) on the regression unproved: no word of the person's admits it" "1|unproved" "$(ck_ans)|$(fc_regline | cut -f2)"
fc_unpage
fc_plan "$(fc_floor "$FC_C" a.test.sh)
$(fc_reads "$FC_C")"
expect_eq "WORD-2 precondition: the whole run at C left a.test.sh red and nothing greened it since: the judge reads the head red" "red" "$(fc_judged)"
fc_release
expect_eq "WORD-2d release approves nothing at an owed head (exit 1), naming that only a proven version is approved" "1|0|yes" "$RC|$(fc_nrel)|$(fc_has "$OUT" 'only on a proven version')"
fc_relask; fc_release
fc_c8
expect_eq "WORD-2e with the release's ask open the approval is refused as well, and current 8 --check refuses (exit 0: would refuse) on the regression owed" "0|1|owed" "$(fc_nrel)|$(ck_ans)|$(fc_regline | cut -f2)"
expect_contains "WORD-2f …the refusal names the pass as the exit" "needs: the pass — a fix row for a.test.sh, then the follower's green run of a version past it" "$(fc_regline)"
expect_absent "WORD-2g …and names no reply" "reply" "$(fc_regline)"
expect_eq "WORD-3c AC-4.4 one predicate: what the page asks and what release approves and leaves the machine on are proof_unproven, defined once; no settlement and no merge-unproved name is left in the code" "1|1|0|1|0" \
  "$(gc '^proof_unproven()' "$FC_LIB/proof.sh")|$(gc 'proof_unproven "$PV_PLAN"' "$BIONIC_HOOKS_DIR/poker/plan.sh")|$(gc 'proof_unproven "$PV_PLAN"' "$BIONIC_HOOKS_DIR/poker/proof.sh")|$(gc 'proof_unproven "$PV_PLAN"' "$BIONIC_HOOKS_DIR/poker/line.sh")|$(cat "$FC_LIB/proof.sh" "$BIONIC_HOOKS_DIR"/poker/*.sh "$FC_LIB/release-early.sh" | gc -E 'merge-unproved|proof_settle_asked|proof_settled')"

section "§IN-PLACE: with no whole run at the head the Tests line names what stands in its place: the last whole run's count and head, the landings since, and each of its reds not since, which a landing's green does not close"
printf 'head=%s dirty=0\nPASS: b.test.sh\nGating: 2 passed, 1 failed\nFailed:\n    - tests/a.test.sh (rc=1)\nrc=1\n' "$FC_C" > "$FC_REC/floor.log"
# The landing green on the floor's red changes the release text alone, so the head stands in the run's place: a landing
# of code past the whole run would leave it uncovered, and the Tests line would name no run in its place.
IP_L="$(s57_commit "$RFC" CHANGELOG.md 'T5: the release text, landed with a green a')"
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
ip_line() { fc_under Tests | awk 'index($0, "whole suite: ") { print; exit }'; }  # -> the whole-suite fact from its mark
ip_landed "$IP_L" T5 > "$FC_SEED"; ip_plan
IP_WANT="no whole run at ${IP_L:0:8}: in its place 2/3 at ${FC_C:0:8}, 2 landings since; red there: a.test.sh not since"
expect_eq "ip0 precondition: the floor's log counts 2/3 with a.test.sh red, and the head is two first-parent commits past it" "a.test.sh|2/3|2" \
  "$(bash -c '. "$1/proof.sh"; proof_floor_owed "$2"; proof_floor_owed "$2" count' _ "$FC_LIB" "$FC_REC/floor.log" | paste -sd'|' -)|$(git -C "$RFC" rev-list --first-parent --count "$FC_C..$IP_L")"
fc_page --preview; IP_CARD="$(ip_line)"
expect_nonempty "ip1 precondition: the page renders its whole-suite line" "$IP_CARD"
expect_contains "(ip1) the Tests line reads no whole run at <h8>: in its place 2/3 at <F8>, 2 landings since; red there: a.test.sh not since, though T5 landed green on it" "whole suite: $IP_WANT" "$IP_CARD"
expect_eq "(ip2) the whole suite is marked ✖️ while a red of the floor stands, whatever landed green on it since, and names the fix row it owes" \
  "✖️ whole suite: $IP_WANT · needs: the pass — a fix row for a.test.sh, then the follower's green run of a version past it" "$IP_CARD"
IP_M="$TMPROOT/ip-mut"
fc_copy "$IP_M"
ip_mutant() {  # <sed program> -> the copy's proof.sh is the real one under <sed program>; prints 1 when that changed it
  sed "$1" "$FC_LIB/proof.sh" > "$IP_M/payload/scripts/lib/proof.sh"
  cmp -s "$FC_LIB/proof.sh" "$IP_M/payload/scripts/lib/proof.sh" && echo 0 || echo 1
}
ip_mut_card() { local p="$POKER"; POKER="$IP_M/hooks/session-poker.sh"; fc_page --preview; POKER="$p"; ip_line; }
IP_M1="$(ip_mutant 's/^\( *\)cnt="\$(proof_floor_owed .*$/\1cnt=""/')"
IP_M1_CARD="$(ip_mut_card)"
expect_eq "ip1m precondition: the plant changed the copy's printer, and its page still prints a whole-suite line" "1|yes" "$IP_M1|$([ -n "$IP_M1_CARD" ] && echo yes)"
expect_ne "(ip1m) the floor printed without its count fails ip1" "✖️ whole suite: $IP_WANT" "$IP_M1_CARD"
ip_landed "$IP_L" T3 T5 > "$FC_SEED"; ip_plan
expect_eq "(ip3) a batch commit that published T3 and T5 is one landing of rows T3,T5" "row=T3,T5" \
  "$(bash "$FC_READER" "$PFC" head-proof 2>/dev/null | awk -v c="$IP_L" '$1 == "landing" && $2 == c { print $3 }')"
fc_reset
rm -f "$FC_SEED" "$FC_REC/floor.log" "$FC_REC"/release-approval-*.md

section "§OWED-FIRST: the red the whole run left outranks a commit no run proved: the floor reads owed, and the release is refused there"
fc_plan "$(fc_floor "$FC_B" a.test.sh)
$(fc_reads "$FC_C")"
expect_eq "OF-1 a whole run at B left a.test.sh red and T1's code at C has no run: the judge reads the head red, naming the suite" "red	a.test.sh" "$(fc_fj)"
expect_eq "OF-1b …proof_merge_ask exits 2 there, printing the owed suite and no merge line" "a.test.sh|rc=2" "$(fc_mu "$FC_R")"
fc_relask; fc_release
fc_c8
expect_eq "OF-3 the release is refused at an owed head, none written: current 8 --check refuses (exit 0: would refuse) on the regression owed, never covered" "0|1|owed" "$(fc_nrel)|$(ck_ans)|$(fc_regline | cut -f2)"
expect_contains "OF-3b …naming the pass or a fix row as the exit" "needs: the pass — a fix row for a.test.sh, then the follower's green run of a version past it" "$(fc_regline)"
expect_absent "OF-3c …and no reply" "reply" "$(fc_regline)"
FC_OFX="$(git -C "$RFC" commit-tree -p "$FC_B" -m 'a whole run off the head line' "$FC_C^{tree}")"
fc_plan "$(fc_floor "$FC_OFX" a.test.sh)
$(fc_reads "$FC_C")"
expect_eq "OF-4 a red whole run off the head's history is no proof of it: the judge reads none, and the ask names the head unproven (exit 0), owing no suite" "none	failed|red at ${FC_OFX:0:8}, not in this head's history; the last whole run read ${FC_OFX:0:12}, which is not in the history of ${FC_R:0:12}|rc=0" "$(fc_fj)|$(fc_mu "$FC_R")"
fc_unpage

section "§UNPROVED-ASK: the page's one approval is one approve admits, where an integrate row waits on the release and where none does"
fc_published T1 "$FC_C" > "$FC_SEED"; fc_unpage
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
  fc_release
  expect_eq "UA-1 AC-4.4 integrate row $FC_UAS: the page asks no release and no merge-unproved on a version no whole run proves, and release is refused (exit 1) with no release approval written" \
    "|0|1|0" "$FC_UAN|$(fc_keys | gc merge-unproved)|$RC|$(fc_nrel)"
done
FC_AT='|by=me|at=2026-10-12T14:00:00Z'; fc_plan "$FC_GOOD"; printf 'run/v1|ev=approval|key=release|head=%s%s\n' "$FC_R" "$FC_AT" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
FC_S0="$(cksum < "$PFC")"; fc_ap release; FC_UA1="$RC|$(cksum < "$PFC")|$(fc_has "$OUT" 'release <version> approves it')"
fc_plan "$(fc_floor "$FC_B")" '/|ev=approval|key=step3|/d'; printf 'run/v1|ev=approval|key=step3%s\n' "$FC_AT" >> "$FC_LOG"; FC_S1="$(cksum < "$PFC")"; fc_ap plan
expect_eq "UA-1b approve release is no verb (exit 2), naming release <version>; the plan's repeat answers already done (exit 0); the plan unchanged by either" "2|$FC_S0|yes|0|$FC_S1" "$FC_UA1|$RC|$(cksum < "$PFC")"
fc_plan "$FC_GOOD" 's/| approval:merge |/| approval:merge, approval:size-room |/'; fc_page
expect_eq "UA-2 a size room an open row waits on is no numbered answer: the page names the command that states it" "0|yes|0" \
  "$FC_RC|$(fc_has "$(fc_out fc_flat)" 'approve size-room --to <n> records it')|$(fc_keys | gc size-room)"
fc_unpage "$FC_SEED"

section "§COVERED: a failed review its fix landing answered stays failing, with the reason unconfirmed, and the judge, the page and the sitrep read one state"
printf 'question: adversarial\nresult: fail\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/x.sh:1 the x writer drops its error\nshown: 1 bash tests/a.test.sh\nsentence: 1 an error in the x writer goes unreported\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_C:0:10}" > "$FC_REC/adversarial-fail.md"
FC_CV_FAIL="$(fc_line review "$FC_C" 2026-10-12T12:30:00Z record/wave-x/adversarial-fail.md adversarial w-read fail piece)
$(fr_call record/wave-x/adversarial-fail.md#1 fix orchestrator 2026-10-12T12:31:00Z)"
cv_card_failing() { fc_under Reviews | gc '^ *✖️'; }
cv_sitrep_failed() {  # [<poker>] -> the sitrep's failed review count over PFC
  fc_in "${1:-$POKER}" sitrep "$PFC" 2>/dev/null \
    | sed -n 's/^reviews: [0-9]* passed, \([0-9]*\) failed, .*/\1/p'
}
fc_plan "$FC_GOOD
$FC_CV_FAIL"
fc_page --preview
expect_contains "COVERED-0 precondition: the Reviews section renders the adversarial line" "adversarial — " "$(cv_reviews)"
expect_contains "COVERED-0b the control: before any fix lands the adversarial line reads failing" "failing" "$(cv_adv)"
expect_eq "COVERED-0c …the judge reads it failing with no reason yet, and the page's failing lines and the sitrep's failed count agree: one each" \
  "failing||1|1" "$(cv_judge)|$(cv_card_failing)|$(cv_sitrep_failed)"
FC_CV_F="$(s57_commit "$RFC" lib/x.sh 'T4: the fix the adversarial reading asked for')"
fc_published T4 "$FC_CV_F" > "$FC_SEED"
FC_CV_BORN="run/v1|ev=born|row=T4|reason=review S2 on|finding=record/wave-x/adversarial-fail.md#1|at=2026-10-12T12:45:00Z"
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN" "" cv_t4_row
fc_page --preview
expect_eq "COVERED-1 AC-3.1 the fix landed at the head and no reading came after: the judge reads the question failing, with the reason unconfirmed" \
  "failing|unconfirmed" "$(cv_judge)"
expect_contains "COVERED-1b …the page's adversarial line says the reason in words" "each finding is fixed or waived, and no reading has passed since" "$(cv_adv)"
expect_absent "COVERED-1c …and never covered (COVERED-1b read the same line)" "covered" "$(cv_adv)"
expect_eq "COVERED-1d …the failed reading keeps the fail mark; the evidence pass beside it, read before the fix landed, loses ✅" "✖️|➖" "$(cv_mark adversarial)|$(cv_mark evidence)"
expect_contains "COVERED-1e AC-33.3 …and its line says it owes one reading of what landed since it passed" "evidence — " "$(cv_reviews)"
expect_contains "COVERED-1f …in those words (COVERED-1e found the line)" "passed, and owes one reading of what landed since" "$(cv_line evidence)"
FC_CV1_CARD="$(cv_card_failing)"; FC_CV1_SR="$(cv_sitrep_failed)"
expect_eq "COVERED-2 the sitrep's failed count over the same fixture agrees with the page: one failing on each" "1|1" "$FC_CV1_CARD|$FC_CV1_SR"
# fails-when: the reason is given when a finding that fails the reading is still open.
fc_plan "$FC_GOOD
$FC_CV_FAIL
$(fr_call record/wave-x/adversarial-fail.md#2 fix orchestrator 2026-10-12T12:32:00Z)
$FC_CV_BORN" "" cv_t4_row
cp "$FC_REC/adversarial-fail.md" "$TMPROOT/cv-one.md"
printf 'finding: 2 S2 on lib/x.sh:1 the x reader drops its error too\nshown: 2 bash tests/a.test.sh\n' >> "$FC_REC/adversarial-fail.md"
sed -i '' 's/^findings: 1$/findings: 2/' "$FC_REC/adversarial-fail.md"
expect_eq "COVERED-2b with a second failing finding no fix answers, the question reads failing with no reason (COVERED-1's extractor)" \
  "failing|" "$(cv_judge)"
cp "$TMPROOT/cv-one.md" "$FC_REC/adversarial-fail.md"
# fails-when: a reviewer's `unrun:` note is not drawn, or is drawn with no landing beside it whose suite ran it or whose census lines name its code.
# The passed questions read past the fix, so the page renders over the failing one.
fc_plan "$FC_GOOD
$(fc_spent adversarial)
$FC_CV_FAIL
$FC_CV_BORN
$(cv_past "$FC_CV_F")" "" cv_t4_row
cv_unrun() {  # <note> <census line> -> yes|yes when the finding's note is drawn, and T4's landing beside it
  sed -i '' '/^unrun:/d' "$FC_REC/adversarial-fail.md"; printf 'unrun: 1 %s\n' "$1" >> "$FC_REC/adversarial-fail.md"; printf '%s\n' "$2" > "$RFC/tests/CENSUS.md"
  fc_page; local f; f="$(fc_under Findings | fc_flat)"; printf '%s|%s' "$(fc_has "$f" "not run again: $1")" "$(fc_has "$f" "T4 at ${FC_CV_F:0:8}")"
}
expect_eq "COVERED-5 AC-7.2 a finding's note of code not run again draws beside it the landing whose suite's census lines name that code; a suite named is matched by the landing that ran it; a census naming it only for a suite no landing ran draws the note with no landing" \
  "yes|yes~yes|yes~yes|" "$(cv_unrun lib/x.sh 'a.test.sh | §A | keep | lib/x.sh: the writer | none')~$(cv_unrun a.test.sh 'b.test.sh | §B | keep | lib/y.sh | none')~$(cv_unrun lib/x.sh 'b.test.sh | §B | keep | lib/x.sh | none')"
FC_CV_W="run/v1|ev=waiver|question=adversarial|head=$FC_CV_F|by=$GIT_AUTHOR_NAME|said=ship it|at=2026-10-12T14:20:00Z"
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN
$FC_CV_W" "" cv_t4_row
fc_page --preview
FC_CV3_CARD="$(cv_card_failing)"
expect_eq "COVERED-3 the person's waiver covers it: the judge reads covered, the page draws no fail mark and the sitrep counts none failed" \
  "covered||➖|0|0" "$(cv_judge)|$(cv_mark adversarial)|$FC_CV3_CARD|$(cv_sitrep_failed)"
FC_CVM="$TMPROOT/cv-mut"
fc_copy "$FC_CVM"
sed 's/if \[ "\$jrc" -ne 2 \]; then/if false; then/' "$BIONIC_HOOKS_DIR/poker/sitrep.sh" > "$FC_CVM/hooks/poker/sitrep.sh"
expect_eq "COVERED-3a the plant changed the copy's sitrep (it reads the one reader today)" "1" \
  "$(cmp -s "$BIONIC_HOOKS_DIR/poker/sitrep.sh" "$FC_CVM/hooks/poker/sitrep.sh" && echo 0 || echo 1)"
expect_eq "COVERED-3b …and the planted sitrep counts the waived review failed while the page reads none: the readers diverge" "0|1" \
  "$FC_CV3_CARD|$(cv_sitrep_failed "$FC_CVM/hooks/session-poker.sh")"
# fails-when: the release approval is approved while a fix landed past a question that passed is unread, or it stays
# refused once one reading past the last fix covers it.
fc_page
expect_eq "COVERED-7 AC-33.3 every question passed or waived and one fix landed past the passes: the page is refused as early (exit 0), and no page is recorded at that head" \
  "0|yes|" "$FC_RC|$(fc_has "$FC_ERR" "RELEASE-EARLY — ")|$(fc_has "$(fc_pages)" "release-approval-${FC_CV_F:0:8}")"
expect_contains "COVERED-7b …naming a question unread at the fix's head" "unregistered at ${FC_CV_F:0:8}" "$FC_ERR"
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN
$FC_CV_W
$(cv_past "$FC_CV_F")" "" cv_t4_row
expect_eq "COVERED-7c one piece reading of each past the fix covers it: every question, its whole lines too, reads covered at the head" \
  "covered" "$(fc_lib 'facts_reviews "$2" "$4"' "$FC_CV_F" | cut -f3 | sort -u | paste -sd, -)"
fc_page
expect_eq "COVERED-7d …and the page renders (exit 0), its page recorded at that head" "0|yes" "$FC_RC|$(fc_has "$(fc_pages)" "release-approval-${FC_CV_F:0:8}")"
[ "$FC_RC" = 0 ] || printf '      the page said: %s\n' "$FC_ERR"
fc_reset
rm -f "$FC_SEED" "$FC_REC"/release-approval-*.md "$FC_REC/adversarial-fail.md" "$RFC/tests/CENSUS.md"
printf 'question: adversarial\nresult: flag\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S3 off lib/x.sh:1 a name could be plainer\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_C:0:10}" > "$FC_REC/adversarial-flag.md"
fc_plan "$FC_GOOD
$(fc_line review "$FC_C" 2026-10-12T12:30:00Z record/wave-x/adversarial-flag.md adversarial w-read flag piece)
$(fr_call record/wave-x/adversarial-flag.md#1 defer orchestrator 2026-10-12T12:31:00Z "" "A name is hard to read.")"
fc_page --preview; FC_CV_NEW="$(bash "$FC_READER" "$PFC" reviews | /usr/bin/grep 'question=adversarial' | tail -1)"
expect_eq "COVERED-4 the reader's newest adversarial reading a flag, the page renders, says its result and draws no pass mark; evidence keeps ✅" \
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
# fails-when: the page's loop puts a waiver decision for every open waive ask whatever the judge reads, so a question whose newest reading passed at the head still asks to be waived and its ask stays open.
printf 'question: structure\nresult: fail\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/x.sh:1 the x writer sizes the page twice\nshown: 1 cat lib/x.sh\nsentence: 1 the page is sized twice\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_C:0:10}" > "$FC_REC/structure-fail.md"
WC_FAIL="$(fc_line review "$FC_C" 2026-10-12T12:30:00Z record/wave-x/structure-fail.md structure w-read fail piece)
$(fr_call record/wave-x/structure-fail.md#1 fix orchestrator 2026-10-12T12:31:00Z)"
fc_record structure-pass structure piece
WC_PASS="$(fc_line review "$FC_C" 2026-10-12T12:40:00Z record/wave-x/structure-pass.md structure w-read pass piece)"
wc_ask() { fc_on_log owed_open waive:structure "waiver: structure" "proof-add: the structure review failed" >/dev/null; }
WC_S="The page is sized twice."; WC_RUN="finding-move record/wave-x/structure-fail.md#1 stated"
# fails-when: the page offers a waiver while work can pass the review, or stays early once the person waives it.
fc_plan "$FC_GOOD
$WC_FAIL"; wc_ask; fc_page; fc_c8; WC_A="structure failed and is yours to pass"; WC_T="task-add --findings record/wave-x/structure-fail.md"
expect_eq "WC-E1 failed once, a fix possible: no page, its early line and current 8 both naming the act" "yes|yes||yes" \
  "$(fc_has "$FC_ERR" "RELEASE-EARLY — $WC_A")|$(fc_has "$FC_ERR" "$WC_T")|$(fc_pages)|$(fc_has "$OUT" "$WC_A")"
poke "$RFC" waive structure --why 'ship it'; WC_P="$RC"
printf 'run/v1|ev=waiver|ground=review:structure|question=structure|head=%s|by=Pat|why=w|via=D1|sum=7|at=2026-10-12T15:00:00Z\n' "$FC_R" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"; fc_page
expect_eq "WC-E2 waive is refused there; once the person rules a decision that releases over it, the page draws" "1|0|yes" "$WC_P|$FC_RC|$(fc_has "$(fc_pages)" "$FC_H8")"
WC_FAIL="$(fc_spent structure)
$WC_FAIL"
fc_plan "$FC_GOOD
$WC_FAIL"; wc_ask; fc_page --preview; WC_P="$FC_RC$(fc_has "$FC_ERR" "$WC_RUN")"; fc_page
expect_eq "WC-0 no sentence: the draw (exit 1) and its preview (exit 0) name its command" "1yes|0yes" "$FC_RC$(fc_has "$FC_ERR" "$WC_RUN")|$WC_P"
sed -i '' 's/ S2 on / S1 on /' "$FC_REC/structure-fail.md"; fc_page
expect_eq "WC-0b an S1 finding is stated as any other: the draw (exit 1) names its command" "1yes" "$FC_RC$(fc_has "$FC_ERR" "$WC_RUN")"
sed -i '' 's/ S1 on / S2 on /' "$FC_REC/structure-fail.md"
wc_draw() {  # <events> -> `<waive:structure decisions on the page>|<waive:structure asks open after the draw>`
  fc_plan "$1"; wc_ask; poke "$RFC" finding-move record/wave-x/structure-fail.md#1 stated "$WC_S"
  local o; o="$(fc_owed | gc -x waive:structure)"; fc_page
  printf '%s|%s|%s|%s' "$o" "$(fc_keys | gc -x waive:structure)" "$(fc_owed | gc -x waive:structure)" "$(fc_decisions | gc -E "^[0-9]+\. $WC_S · ")"
}
expect_eq "WC-1 the control: with the failed reading newest, the ask is open, the page puts its waiver decision and the ask stays open" \
  "1|1|1|1" "$(wc_draw "$FC_GOOD
$WC_FAIL")"
# fails-when: the replay table holds a command the tool refuses: `waive` over a review that failed.
expect_eq "WC-1b …its replay line names the decision that releases over a failed review, never waive, which refuses it" "1|0" \
  "$(fc_table | gc '|key=waive:structure|default=decisions put .*release-over|')|$(fc_table | gc '|default=waive structure|')"
expect_eq "WC-2 AC-28.1 a passing reading after it at the head: the open ask gets no waiver decision on the page (WC-1's extractor), and no such ask is open after it" \
  "1|0|0|0" "$(wc_draw "$FC_GOOD
$WC_FAIL
$WC_PASS")"
fc_unpage "$FC_REC/structure-fail.md" "$FC_REC/structure-pass.md"

section "§FAILED: a question whose last reading failed is printed failed, its unread fixes are said in words, and its readings and passes of the loop are counted"
# fails-when: the print leaves a question whose last reading failed out of its failed facts; the review fact gives a code
# word where each finding is answered and no reading passed since; a question read three times shows no count.
bf_ask() { fc_on_log owed_open waive:adversarial "waiver: adversarial" "proof-add: the adversarial review failed" >/dev/null; }
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 1 > "$FC_REC/bf-fail.md"
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 1 > "$FC_REC/bf-fail-2.md"
BF_FAIL="$(fr_proof "$FC_C" record/wave-x/bf-fail.md adversarial fail piece 2026-10-12T12:30:00Z)
$(for k in 1 2 3; do fr_call "record/wave-x/bf-fail.md#$k" fix orchestrator 2026-10-12T12:30:30Z; done)"
fc_good
expect_eq "BF-0 the control: every reading passed, so the print names no question failed" "0|" "$FC_RC|$(fc_facts failed)"
expect_eq "BF-0b AC-4.3 …and every question read shows its count: adversarial, passed piece and whole, 2 readings; evidence, read once, 1" "yes|yes" \
  "$(fc_has "$(cv_line adversarial)" "adversarial — 2 readings, no loop; ")|$(fc_has "$(cv_line evidence)" "evidence — 1 reading, no loop; ")"
BF_F="$(s57_commit "$RFC" lib/x.sh 'T4: the fix the adversarial reading asked for')"
fr_landed T4 "$BF_F" 40 > "$FC_SEED"
fc_plan "$FC_GOOD
$BF_FAIL
$(fr_born T4 record/wave-x/bf-fail.md#1 2026-10-12T12:45:00Z)" "" cv_t4_row
fc_page --preview
expect_eq "BF-1 precondition: the fix landed and no reading came after, so the judge reads the question failing, unconfirmed" \
  "0|failing|unconfirmed" "$FC_RC|$(cv_judge)"
expect_eq "BF-2 AC-4.1 the print names the question failed" "adversarial" "$(fc_facts failed)"
expect_contains "BF-3 AC-4.2 the question's Reviews line says in words that each finding is answered and no reading has passed since" \
  "each finding is fixed or waived, and no reading has passed since" "$(cv_adv)"
expect_contains "BF-3b AC-4.3 …and counts its three readings, the piece and whole passes and the fail, and no pass of the loop" \
  "3 readings, no loop" "$(cv_adv)"
fc_plan "$FC_GOOD
$(fc_spent adversarial)
$BF_FAIL
$(fr_born T4 record/wave-x/bf-fail.md#1 2026-10-12T12:45:00Z)
$(cv_past "$BF_F")" "" cv_t4_row
bf_ask; fc_page
expect_eq "BF-4 printed for real with the waiver's ask open, the waiver is a numbered decision of the print" \
  "0|waive:adversarial" "$FC_RC|$(fc_decision "The adversarial review" | awk -F' · ' '{ print $2 }')"
rm -f "$FC_SEED"; fc_reset
fc_plan "$FC_GOOD
$BF_FAIL
$(fr_proof "$FC_C" record/wave-x/bf-fail-2.md adversarial fail piece 2026-10-12T12:50:00Z)
$(fr_diagnosis dg1 adversarial 1792000500 2026-10-12T12:55:00Z)" '/adversarial-whole\.md/d'
fc_page --preview
expect_contains "BF-5 AC-4.3 three readings, a pass and two fails, and one diagnosis of one question: its line counts both" "3 readings, 1 pass of the loop" "$(cv_adv)"
expect_eq "BF-5b …and the print still names it failed" "adversarial" "$(fc_facts failed)"
# fails-when: code in hooks or payload/scripts spells the review questions, so one added to PROOF_QUESTIONS goes unwalked.
# The rule is tests/lib/lint.sh's ONCE rule `questions`, which every merge judges; lib/proof.sh, the home, is its positive
# control, and a tree holding the home and a planted walk is the lint's.
LINT_TMP="$TMPROOT/lint"; mkdir -p "$LINT_TMP" && . "$BIONIC_SCRIPTS_DIR/tests/lib/lint.sh"
BF_T="$TMPROOT/bf-questions"; mkdir -p "$BF_T/hooks" "$BF_T/payload/scripts/lib"
cp "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/proof.sh" "$BF_T/payload/scripts/lib/proof.sh"
printf '%s\n' 'bf_walk() { for q in evidence adversarial structure; do echo "$q"; done; }' > "$BF_T/hooks/bf.sh"
BF_Q="$(once_sites "$BIONIC_SCRIPTS_DIR" questions 2>&1 | cut -d: -f1 | LC_ALL=C sort -u | tr '\n' ' ')|$(once_judge "$BIONIC_SCRIPTS_DIR" questions 2>&1)"
expect_eq "BF-6 hooks and payload/scripts walk and test the review questions only through lib/proof.sh's one list" "payload/scripts/lib/proof.sh |" "$BF_Q"
expect_eq "BF-6b …and the lint names a planted walk by its site, with the home" "hooks/bf.sh:1 questions home=payload/scripts/lib/proof.sh" \
  "$(once_judge "$BF_T" questions 2>&1 | awk '{ print $2, $3, $4 }')"
fc_unpage "$FC_REC/bf-fail.md" "$FC_REC/bf-fail-2.md"

section "§WAIVED-SAID: a failed review whose finding the person waived is said fixed or waived, never that its fix landed (AC-1.3)"
# fails-when: a sentence says a fix landed where a waiver answered the finding and nothing landed.
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 1 > "$FC_REC/bf-fail.md"; echo 'refutes: 1 AC-1.1' >> "$FC_REC/bf-fail.md"
fc_plan "$FC_GOOD
$BF_FAIL
run/v1|ev=waiver|ac=AC-1.1|head=$FC_C|by=Pat|said=w|at=2026-10-12T12:50:00Z"
fc_page --preview; WS_T="$(fc_in "$POKER" tick 2>&1)"
expect_eq "WS-1 precondition: nothing landed since the reading, and the judge reads the question failing, unconfirmed" "0|failing|unconfirmed" \
  "$(/usr/bin/grep -c 'ev=published|row=T4' "$FC_LOG")|$(cv_judge)"
ws_said() { printf '%s|%s' "$(/usr/bin/grep -ciE 'fixed or waived|confirming read' <<< "$1")" "$(/usr/bin/grep -ciE 'fix(es)? (has |have )?landed|landed fix' <<< "$1")"; }
expect_eq "WS-2 AC-1.3 the page and the tick say so in words, and neither says a fix landed" "1|0 1|0" "$(ws_said "$(cv_adv)") $(ws_said "$WS_T")"
rm -f "$FC_REC/bf-fail.md"; fc_reset
# fails-when: a finding a waiver settles is printed as one to fix or counted open, another is printed waived, or a spent
# loop lists a fixed or a waived one.
ws_r() { sed -n 's|.*/\([a-z-]*\.md#[0-9]\) S2 on \([a-z]*\) ".*|\1=\2|p' <<< "$1" | paste -sd' ' -; }
ws_n() { sed -n "s|.* open-findings=\([0-9]*\) record=record/wave-x/$1\.md\$|\1|p" <<< "$WS_S"; }
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 2 > "$FC_REC/bf-fail.md"; echo 'refutes: 1 AC-1.1' >> "$FC_REC/bf-fail.md"
fr_record "${FC_B:0:10}" "${FC_C:0:10}" structure fail piece 2 > "$FC_REC/ws.md"
WS_EVS="$FC_GOOD
$BF_FAIL
$(fr_proof "$FC_C" record/wave-x/ws.md structure fail piece 2026-10-12T12:31:00Z)
$(for k in 1 2; do fr_call "record/wave-x/ws.md#$k" fix orchestrator 2026-10-12T12:31:30Z; done)
$(fr_born T6 record/wave-x/ws.md#2 2026-10-12T12:47:00Z)
$(fc_deferred record/wave-x/adversarial.md#1)
run/v1|ev=waiver|question=structure|head=$FC_C|by=Pat|said=w|at=2026-10-12T12:51:00Z"
fc_plan "$WS_EVS" "" fc_t6_row; WS_S="$(fc_in "$POKER" sitrep "$PFC" 2>/dev/null)"
expect_eq "WS-3 AC-1.3 the sitrep counts open all but what the review's waiver settles" "2|1" "$(ws_n bf-fail)|$(ws_n ws)"
fc_plan "$WS_EVS
run/v1|ev=waiver|ac=AC-1.1|head=$FC_C|by=Pat|said=w|at=2026-10-12T12:52:00Z" "" fc_t6_row
WS_WANT="bf-fail.md#1=waived bf-fail.md#2=fix ws.md#1=waived ws.md#2=fix"
expect_eq "WS-4 AC-1.3 the tick says waived what a waiver settles, fix the control and the one with a fix task" \
  "$WS_WANT" "$(ws_r "$(fc_in "$POKER" tick 2>&1 | grep -F 'poker: FINDING ')")"
printf 'release-check: bash tests/a.test.sh\n' > "$RFC/.bionic/config.yaml"; poke "$RFC" release-check
expect_eq "WS-5 AC-1.3 the release check says the same" "$WS_WANT" "$(ws_r "$(grep -F 'release-check — finding ' <<< "$OUT")")"
rm -f "$RFC/.bionic/config.yaml"
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 3 > "$FC_REC/bf-fail.md"; echo 'refutes: 2 AC-1.1' >> "$FC_REC/bf-fail.md"
fr_landed T4 "$BF_F" 40 > "$FC_SEED"
fc_plan "$FC_GOOD
$(fc_spent adversarial)
$BF_FAIL
$(fr_born T4 record/wave-x/bf-fail.md#1 2026-10-12T12:45:00Z)
run/v1|ev=waiver|ac=AC-1.1|head=$FC_C|by=Pat|said=w|at=2026-10-12T12:50:00Z" "" cv_t4_row
poke "$RFC" diagnose adversarial x --cause c --belongs b --missed m --adds 5
WS_L="$(grep -F 'Open findings: ' <<< "$OUT")"
expect_eq "WS-6 a spent loop's question lists the open finding, not the fixed one" \
  "yes|" "$(fc_has "$WS_L" 'bf-fail.md#3')|$(fc_has "$WS_L" 'bf-fail.md#1')"
expect_eq "WS-7 AC-1.3 ...nor the waived one" "yes|" "$(fc_has "$WS_L" 'bf-fail.md#3')|$(fc_has "$WS_L" 'bf-fail.md#2')"
rm -f "$FC_SEED" "$FC_REC/bf-fail.md" "$FC_REC/ws.md"; fc_reset

section "§ALL-WEIGHED: once each cause of a review is fixed and read again, shipped or ruled by the person, no review reads failing and the release approval is offered, whatever the ratings and the word the reviewer wrote (AC-5.2)"
# fails-when: the judge takes the word the reviewer wrote, so a review whose every cause ships reads failing, or one no
# cause of which has a call reads covered; a cause with no call is said called to fix, or its question read again over it.
AL_R=record/wave-x/all-weighed.md
al_plan() {  # <the word the reviewer wrote> <calls and later events> -> PFC, the review of three causes rated S2 on newest
  fr_causes "${FC_B:0:10}" "${FC_C:0:10}" adversarial flag piece "S2 on no lib/x.sh:1" "S2 on no lib/x.sh:2" "S2 on no lib/x.sh:3" \
    | sed "s/^result: .*/result: $1/" > "$FC_REC/all-weighed.md"
  fc_plan "$FC_GOOD
$(fr_proof "$FC_C" "$AL_R" adversarial "$1" piece 2026-10-12T12:30:00Z)
$2" "" cv_t4_row
}
al_call() { fr_call "$AL_R#$1" "$2" "$3" "2026-10-12T12:4$1:00Z" "" "Writer $1 can drop an error."; }  # <n> <fix|defer> <by> -> the call on cause <n>
AL_SHIP="$(al_call 2 defer orchestrator)"; AL_RULED="$(al_call 3 defer Pat)"
al_judged() { al_plan "$1" "$2"; cv_judge; }
rm -f "$FC_SEED"
expect_eq "AL-1 no cause has a call: the question is failing, and what it waits on is their weighing" "failing|unweighed" "$(al_judged flag "")"
expect_eq "AL-2 one is called to fix and none has landed: it is failing on that fix, the others weighed or not" "failing|~failing|" \
  "$(al_judged flag "$(al_call 1 fix orchestrator)")~$(al_judged flag "$(al_call 1 fix orchestrator)
$AL_SHIP
$AL_RULED")"
AL_F="$(s57_commit "$RFC" lib/x.sh 'T4: the fix of the first cause')"; fr_landed T4 "$AL_F" 40 > "$FC_SEED"
AL_FIX="$(al_call 1 fix orchestrator)
$(fr_born T4 "$AL_R#1" 2026-10-12T12:45:00Z)"
expect_eq "AL-3 that fix has landed and one cause has no call: the weighing holds the confirming read" "failing|unweighed" \
  "$(al_judged flag "$AL_FIX
$AL_SHIP")"
expect_eq "AL-4 one fixed, one shipped, one ruled by the person: the question waits on its confirming read alone" "failing|unconfirmed" \
  "$(al_judged flag "$AL_FIX
$AL_SHIP
$AL_RULED")"
fc_record adversarial-2 adversarial piece
al_plan flag "$AL_FIX
$AL_SHIP
$AL_RULED
$(fc_floor "$AL_F")
$(cv_past "$AL_F")
$(fr_proof "$AL_F" record/wave-x/adversarial-2.md adversarial pass piece 2026-10-12T14:31:00Z)"
fc_page
expect_eq "AL-5 AC-5.2 the fix read again: no review reads failing, and the page draws and offers the release approval" "covered||0|yes|" \
  "$(cv_judge)|$FC_RC|$(/usr/bin/grep -qF '|key=approve:release|' "$FC_REC/release-approval-${AL_F:0:8}.md" 2>/dev/null && echo yes)|$(fc_facts failed)"
[ "$FC_RC" = 0 ] || printf '      the page said: %s\n' "$FC_ERR"
rm -f "$FC_SEED"; fc_reset; fc_unpage
al_plan fail "$(al_call 1 defer orchestrator)
$AL_SHIP
$AL_RULED"; fc_page
expect_eq "AL-6 each cause ships and the log holds the word fail: the question is covered, and the approval is offered" "covered||0|yes" \
  "$(cv_judge)|$FC_RC|$(fc_keys | /usr/bin/grep -x approve:release >/dev/null && echo yes)"
fc_unpage "$FC_REC/all-weighed.md" "$FC_REC/adversarial-2.md"

section "§TASK: a run with no release row is asked the release approval at the advance to 8 and at the close, and its page asks what the gate owes"
# fails-when: the release is put with no number, or a new one when its page is drawn again; current 8 or the close admits the run with its page unanswered, or refuses after the typed reply; or the page's owed rows differ from the gate's, or no renewal is put where a fix landed past the approved head.
fc_task_plan() {  # <rigor> -> PFC: the task-scale run at <rigor>
  local q; FC_RIGOR="$1"
  fc_plan "$(for q in evidence adversarial structure; do fc_line review "$FC_C" 2026-10-12T12:00:00Z "record/wave-x/$q.md" "$q" w-read "$([ "$q" = evidence ] && echo flag || echo pass)" whole; done
    fr_call "$FC_FID" defer orchestrator 2026-10-12T12:01:00Z "" "A message could be clearer.")" "" fc_task
}
fc_owes() {  # -> the page's owed rows|the rows the gate's two asks at 8 name
  printf '%s|' "$(fc_keys | sed -n 's/^row://p' | sort | paste -sd' ' -)"
  bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/proof.sh" && . "$1/walls.sh" && PLAN="$2" && { matrix_unruled "$2" 8; matrix_load "$2" &&
    matrix_table_rows | while IFS=$'"'"'\037'"'"' read -r a t s e u c w; do ! matrix_row_awaits "$t" "$s" "$u" "$c" "$w" || echo "$a"; done; } | sort -u | paste -sd" " -' _ "$FC_LIB" "$PFC" "$FC_R" 2>/dev/null
}
fc_close() { fc_in "${FC_READER%/*}/close-out.sh" "$PFC" check 2>/dev/null | /usr/bin/grep -m1 '^facts: '; }
fc_task_plan double; fc_page; FC_TD="$(fc_owes)"
fc_task_plan single
expect_eq "TASK-0 precondition: the page has an integrate row, no documents or test row, and is at single rigor" "1|0|single" \
  "$(gc '| integrate |' "$PFC")|$(gc -E '\| (doc|test) \|' "$PFC")|$(sed -n 's/^rigor: //p' "$PFC")"
fc_page
expect_eq "TASK-1 the page is drawn (exit 0) and puts the release approval" "0|yes" "$FC_RC|$(fc_keys | grep -qx approve:release && echo yes)"
FC_RN="$(fc_on_log owed_list | sed -nE 's/^approve:release.*	(D[0-9]+) · .*/\1/p')"
expect_eq "TASK-1b AC-15.4 …whose line opens on the number its ask opened with, which the page put again keeps" "yes|1|1" \
  "${FC_RN:+yes}|$(fc_facts decision | gc -E "^$FC_RN · [0-9]+\. ")|$(fc_page; fc_facts decision | gc -E "^$FC_RN · [0-9]+\. ")"
expect_eq "TASK-2 its owed rows are the gate's: at single the person's check alone, at double the auditor's row too" "AC-1.1|AC-1.1|AC-1.1 AC-1.2|AC-1.1 AC-1.2" "$(fc_owes)|$FC_TD"
expect_contains "TASK-2b …and at single the row the evidence review did not confirm reads proved" "acceptance — 1 of 1 criterion proved; yours, counted apart: 0 of 1 criterion proved; 1 awaiting your confirmation" "$(fc_under Tests)"
fc_c8
expect_eq "TASK-3 with the page unanswered, current 8 --check refuses (exit 0: would refuse), naming the row awaiting its person" "1|yes" "$(ck_ans)|$(fc_has "$OUT" 'AC-1.1 awaits its person')"
expect_contains "TASK-4 …and the close refuses on it" "facts: WOULD REFUSE — no approved: release line names a head" "$(fc_close)"
fc_approved; FC_TR="$RC|$(fc_appr release | grep -c "|head=$FC_R|")"
fc_ap AC-1.1; fc_c8
expect_eq "TASK-5 the release approved at the head, as release records it (exit 0), and AC-1.1 confirmed: current 8 --check is admitted" "0|1|0" "$FC_TR|$(ck_ans)"
expect_eq "TASK-6 …and the close reads every fact holding" "facts: every fact the run owes holds at $FC_R" "$(fc_close)"
FC_TF="$(s57_commit "$RFC" lib/x.sh 'T5: a fix past the approval')"
printf 'question: adversarial\nresult: fail\nscope: whole\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/x.sh:1 the value is lost\nsentence: 1 the value you saved is lost\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_TF:0:10}" > "$FC_REC/adversarial-fail.md"
fc_plan "run/v1|ev=approval|key=release|by=$GIT_AUTHOR_NAME|head=$FC_R|said=release 1.0.0|at=2026-10-12T14:00:00Z
$(for q in evidence adversarial structure; do fc_line review "$FC_TF" 2026-10-12T15:00:00Z "record/wave-x/$q$([ "$q" != adversarial ] || echo -fail).md" "$q" w-read "$([ "$q" = adversarial ] && echo fail || echo pass)" whole; done)
$(fc_spent adversarial | sed 's/12T11:/12T14:/')
$(fr_call record/wave-x/adversarial-fail.md#1 fix orchestrator 2026-10-12T15:01:00Z "" "The value you saved is lost.")" "" fc_task
fc_page; FC_TK="$FC_RC|$(gc '|key=approve:release|' "$FC_REC/release-approval-${FC_TF:0:8}.md" 2>/dev/null)"
fc_c8
expect_eq "TASK-7 a fix past the approved head, its review failing: current 8 refuses on the review alone (exit 0: would refuse), and the page drawn there puts the release again (exit 0)" \
  "1|1|0|0|1" "$(ck_ans)|$(printf '%s\n' "$OUT" | gc '^review	adversarial	.*failing')|$(printf '%s\n' "$OUT" | gc 'approved for release')|$FC_TK"
expect_contains "TASK-8 …with no reply the close refuses, naming both heads" "the working head ${FC_TF:0:12} is not the head the user approved for release, ${FC_R:0:12}" "$(fc_close)"
fc_approved; FC_TR="$RC|$(fc_appr release | grep -c "|head=$FC_TF|")"
printf 'run/v1|ev=waiver|question=adversarial|head=%s|by=%s|said=waive|at=2026-10-12T15:10:00Z\n' "$FC_TF" "$GIT_AUTHOR_NAME" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
fc_ap AC-1.1; fc_c8
expect_eq "TASK-9 the release approved again at the fix's head (exit 0) and its failing review waived; current 8 --check and the close pass" \
  "0|1|0|facts: every fact the run owes holds at $FC_TF" "$FC_TR|$(ck_ans)|$(fc_close)"
fc_reset
fc_unpage "$FC_REC/adversarial-fail.md"

section "§AGAIN: a release and a merge asked again at a later head are sent and stay open while the older approvals stand, and are then approved there"
# fails-when: an approval given at an earlier head answers the question put again, so a tick closes it unsent and approve merge finds no ask.
channel_on "$FC_CFG"; mkdir "$TMPROOT/an"; printf '#!/bin/bash\necho >> "%s"\n' "$TMPROOT/an/sent" > "$TMPROOT/an/curl"; chmod +x "$TMPROOT/an/curl"
git -C "$RFC" reset -q --hard "$FC_F6"
fc_plan "$(fc_floor "$FC_F6")
$(fc_reads "$FC_F6")
$(printf "run/v1|ev=approval|key=%s|by=f|head=$FC_R|said=y|at=2026-10-12T14:00:00Z\n" release merge)
run/v1|ev=published|part=pr|url=https://h/1|branch=wave/01-fixture|commit=$FC_F6|base=main|by=publish|at=2026-10-12T14:01:00Z"
fc_page; AN_K='^approve:'
an_open() { fc_owed | /usr/bin/grep "$AN_K" | sort | paste -sd' ' -; }
an_at() { for k in release merge; do fc_appr "$k" | gc "|head=$FC_F6|"; done | paste -sd' ' -; }
expect_eq "AGAIN-0 precondition: the page at the fix's head puts both again, neither approved there" "0|approve:merge approve:release|0 0" "$FC_RC|$(an_open)|$(an_at)"
PATH="$TMPROOT/an:$PATH" poke "$RFC" tick; PATH="$TMPROOT/an:$PATH" poke "$RFC" tick --watch
expect_eq "AGAIN-1 a tick and a watcher's pass leave both open, each sent once" "approve:merge approve:release|2" "$(an_open)|$(gc '' "$TMPROOT/an/sent")"
fc_ap merge; AN_R="$RC"; fc_release
expect_eq "AGAIN-2 approve merge and release each approve at the new head and close their ask" "0|0|1 1|" "$AN_R|$RC|$(an_at)|$(an_open)"
channel_off "$FC_CFG"; fc_reset; fc_unpage

section "§AGREE: the page owes the gate's settles, and current 8 --check advances exactly when none is owed"
# fails-when: a waived row reads as awaiting, or the page works the rows out beside the gate's answer.
ag_t4() { sed 's/^| — | AC-1\.1 | T1 |/| — | AC-1.1 | T4 |/' "$1" > "$1.n" && mv "$1.n" "$1"; }
AG_W="run/v1|ev=waiver|ac=AC-1.1|head=$FC_R|by=$GIT_AUTHOR_NAME|why=w|at=2026-10-12T14:10:00Z"
AG_A="run/v1|ev=approval|key=release|by=$GIT_AUTHOR_NAME|head=$FC_R|said=release 1.0.0|at=2026-10-12T14:20:00Z"
ag() { fc_plan "$1" "" "${2:-}"; ag_read; }
ag_read() {  # -> AG: the page's row and waive items|the gate's settles|the advance's answer
  fc_page
  AG="$(fc_keys | /usr/bin/grep -E '^(row|waive):' | sort | paste -sd' ' -)|$(fc_early 2>/dev/null | sed -n 's/^settles: //p' | sort | paste -sd' ' -)"
  fc_c8; AG="$AG|$(ck_ans)"
}
ag "$FC_GOOD
$AG_W
$AG_A" ag_t4
expect_eq "AGREE-A1 a waived tier-4 row: nothing owed, the advance admitted" "||0" "$AG"
expect_contains "AGREE-A1b …drawn waived" "acceptance — 0 of 1 criterion proved; 1 owed by the close; yours, counted apart: 0 of 1 criterion proved; 1 waived by you" "$(fc_tests)"
ag "$FC_GOOD"
expect_eq "AGREE-A2 unapproved: the page's own question is the one settle, owed by neither; the advance refuses" \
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
$(fc_spent adversarial)
$(fc_line review "$FC_C" 2026-10-12T15:00:00Z record/wave-x/ag-fail.md adversarial w-read fail whole)
$(fr_call record/wave-x/ag-fail.md#1 fix orchestrator 2026-10-12T15:01:00Z "" "The value you saved is lost.")" ag_t4
expect_eq "AGREE-A4 a failing review beside a waived row: the same items; the advance refuses" \
  "waive:adversarial|waive:adversarial|1" "$AG"
ra_adv() {  # [<poker>] -> RA: the ledger before|current 8's exit|the ledger after, over a run owing a row ruling and a failing review
  fc_plan "$FC_GOOD
$AG_A
$(fc_spent adversarial)
$(fc_line review "$FC_C" 2026-10-12T15:00:00Z record/wave-x/ag-fail.md adversarial w-read fail whole)" "" ag_t4
  bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_open approve:merge "approval: merge" planted' _ "$FC_LIB" "$RFC" "$SID" >/dev/null 2>&1
  RA="$(fc_owed | sort | paste -sd' ' -)"; local p="$POKER"; POKER="${1:-$POKER}"; poke "$RFC" current 8; POKER="$p"
  RA="$RA|$RC|$(fc_owed | sort | paste -sd' ' -)"
}
ra_adv
expect_eq "st9 precondition: current 8 refuses on the failing review and on AC-1.1" "yes|yes" \
  "$(fc_has "$OUT" "$(printf 'review\tadversarial\t')")|$(fc_has "$OUT" 'AC-1.1')"
expect_eq "(st9) a refused advance leaves the ledger as it was" "approve:merge|1|approve:merge" "$RA"
AG_M="$TMPROOT/ag-mut"; fc_copy "$AG_M"
awk '/^cur8_owed_waivers\(\)/ { w = 1 } w && /^  \[ "\$#" -ge 2 \] \|\| return 0$/ { print; print "  for k in $2; do OWED_ROOT=\"$PV_REPO\" owed_open \"row:$k\" \"row: $k\" x >/dev/null 2>&1; done"; w = 0; n++; next }
  { print } END { print n + 0 > "/dev/stderr" }' "$BIONIC_HOOKS_DIR/poker/judge.sh" > "$AG_M/hooks/poker/judge.sh" 2> "$TMPROOT/ra-mut.n"
ra_adv "$AG_M/hooks/session-poker.sh"
expect_eq "st9-mut the judge's copy opening each unruled row's ask adds one line and parses; its advance still refuses and opens row:AC-1.1, so st9 reads red" \
  "1 0|approve:merge|1|approve:merge row:AC-1.1" "$(cat "$TMPROOT/ra-mut.n") $(bash -n "$AG_M/hooks/poker/judge.sh"; echo "$?")|$RA"
AG_S="$AG_A
$(for q in evidence adversarial structure; do fc_line review "$FC_C" 2026-10-12T12:00:00Z "record/wave-x/$q.md" "$q" w-read pass whole; done)"
FC_RIGOR=single; ag "$AG_S" fc_task
expect_eq "AGREE-A5 single rigor, a row awaiting its person: owed by both; the advance refuses" "row:AC-1.1|row:AC-1.1|1" "$AG"
ag_rounds() { fc_on_log owed_rounds "row:AC-1\.1" "$PFC" "$RFC" | cut -f2,3 | paste -sd' ' -; }
fc_page; AG_N="$(ag_rounds)"
expect_eq "AGREE-A5a (st9b) the page's acting render opens the row: ask it puts, one round over two renders" "1	open" "$AG_N"
ag_c() { fc_ap AC-1.1; AG_C="$AG_C|$RC|$(fc_appr AC-1.1 | grep -c .)"; }
fc_unpage; fc_plan "$AG_S" "" fc_task; AG_C=; ag_c; fc_page; ag_c
expect_eq "AGREE-A5c a confirmation is refused with no ask open, and taken once the page opens row:AC-1.1, closing it" "|1|0|0|1|1	closed" "$AG_C|$(ag_rounds)"
fc_unpage "$FC_REC"/ag-fail.md*

section "§CONFIRMED-NOT-EARLY: a person's criterion confirmed with no proof stays owed, and the release asked again does not read as early"
# fails-when: an approval alone discharges the criterion, so the gate words its refusal as for a proved row and the release reads early.
cn_t4() { ag_t4 "$1"; CN_P="$(/usr/bin/grep '|ac=AC-1\.1|' "$FC_EV")"; fc_inplace "$FC_EV" /usr/bin/grep -v '|ac=AC-1\.1|'; }  # <page> -> its first criterion the person's own, its proof taken out into CN_P
cn_cell() { fc_lib '. "$1/reader.sh"; reader_cells "$2"' | awk -F'\037' '$1 == "AC-1.1" { print $2 ":" $3 ":" ($7 != "") }'; }
ag "$FC_GOOD
$AG_A" cn_t4; fc_ap AC-1.1; CN_RC="$RC"; fc_unpage; ag_read; poke "$RFC" current 7 --check
expect_eq "CN-1 its person confirms it (exit 0) and the release is asked again: pending and confirmed, owed by the page and the gate, not early; step 7 refuses" \
  "0|pending::1|row:AC-1.1|row:AC-1.1|settles: row:AC-1.1|1" "$CN_RC|$(cn_cell)|${AG%|*}|$(fc_early)|$(ck_ans)"
printf '%s\n' "$CN_P" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
fc_unpage; ag_read
expect_eq "CN-2 …its proof discharges it, the confirmation kept: nothing owed, the advance admitted" "discharged:proof:1|||0" "$(cn_cell)|$AG"
fc_unpage

finish
