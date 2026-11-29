#!/bin/bash
# tests/release-approval.test.sh — THE RELEASE APPROVAL CARD, part 1 of 2: every section but the merge without a whole run
# at the head (part 2). Its header, world and helpers are tests/release-approval.prelude.sh's.
#
# Usage: bash tests/release-approval.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/release-approval.prelude.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

# ck_said <rc> <output> -> <rc>:<advance|refuse>: the checked advance's exit and the answer its verdict line gives. The
# check exits 0 on either answer, so the answer is read from its words, never from the exit alone.
ck_said() {
  printf '%s:%s' "$1" "$(printf '%s\n' "$2" | awk 'index($0, "--check: would advance") { print "advance"; exit }
    index($0, "--check: would refuse") { print "refuse"; exit }')"
}
# A row's state is the reader's cell answer, a waiver event read as waived: the waiver leaves the table's text as it was.
fc_row() { bash "${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh" "$PFC" cell "$1" | awk -F= '$1 == "state" { s = $2 } $1 == "by" { b = $2 }
  END { print (b == "waiver") ? "waived" : s }'; }

section "§NAME: the card is the release approval card; the old name is read only as an alias and as the stem of pages already written"
# The old spelling is built from parts so this file, which the sweep reads too, never spells it.
RN_W="review"
RN_ROOT="$(cd "${BIONIC_HOOKS_DIR}/.." && pwd)"
# The sweep reads the shipped trees only. CHANGELOG.md and docs/adrs/ are history: they say what a thing was called when it
# was written, and are outside these five trees, so nothing here exempts them by name.
rn_sweep() {  # <root> -> file:line:text for every line under the shipped trees that spells the old name, either way
  ( cd "$1" && /usr/bin/grep -rniE "${RN_W}[ -]results" payload hooks tests skills agents-src 2>/dev/null )
}
# The sweep finds each spelling it is asked to find, in a tree that plants them (so an empty answer below means something).
mkdir -p "$TMPROOT/rn-plant/skills" "$TMPROOT/rn-plant/hooks"
printf 'the %s-results page\nthe %s results card\nThe %s Results page\n' "$RN_W" "$RN_W" "$RN_W" > "$TMPROOT/rn-plant/skills/x.md"
expect_eq "NAME-1 the sweep finds the hyphenated, the spaced and the capitalised spelling in a planted tree" "3" \
  "$(rn_sweep "$TMPROOT/rn-plant" | wc -l | tr -d ' ')"
RN_ALL="$(rn_sweep "$RN_ROOT")"
RN_KEPT='^hooks/session-poker\.sh:[0-9]+:RR_OLD_VERB="'"${RN_W}"'-results"'
expect_eq "NAME-2 the old name is spelled once in the shipped trees: the alias constant in session-poker.sh" "1" \
  "$(printf '%s\n' "$RN_ALL" | /usr/bin/grep -cE "$RN_KEPT")"
expect_empty "NAME-3 …and nowhere else under payload, hooks, tests, skills and agents-src" \
  "$(printf '%s\n' "$RN_ALL" | /usr/bin/grep -vE "$RN_KEPT")"
rn_run() {  # <verb> [<arg>...] -> RN_RC, RN_OUT, RN_ERR of the verb with no session, run in the fixture
  ( cd "$RFC" && exec env -u CLAUDE_CODE_SESSION_ID bash "$POKER" "$@" ) > "$TMPROOT/rn.out" 2> "$TMPROOT/rn.err"
  RN_RC=$?; RN_OUT="$(cat "$TMPROOT/rn.out")"; RN_ERR="$(cat "$TMPROOT/rn.err")"
}
rn_run release-approval --help
expect_eq "NAME-4 release-approval --help exits 0 and names itself on stdout" "0|yes" \
  "$RN_RC|$(printf '%s\n' "$RN_OUT" | /usr/bin/grep -q 'release-approval' && echo yes)"
RN_HELP="$RN_OUT"
rn_run "${RN_W}-results" --help
expect_eq "NAME-5 the old verb is an alias: it exits 0, prints the same help, and says the new name once on stderr" \
  "0|yes|poker: ${RN_W}-results is now release-approval|1" \
  "$RN_RC|$([ "$RN_OUT" = "$RN_HELP" ] && echo yes)|$RN_ERR|$(printf '%s\n' "$RN_ERR" | wc -l | tr -d ' ')"

section "§SHAPE: the page is the prototype's, in plain text, recorded with its replay table (AC-13.1, AC-13.4; D8)"
# fails-when: a section is missing or out of order; a markdown label, a record path or a quotation is printed; the
# old name prints; a finding line does not open on its severity code and three spaces; a decision does not say the
# recommendation before the default; the record is not written or does not open on the page.
# The gate admits the run at 6 to 8 while the unrun criterion is the close's; owed now, it is the one refusal, the
# card's own decision.
fc_plan "$FC_GOOD"
for fc_n in 6 7; do
  poke "$RFC" current "$fc_n" --check
  expect_eq "SHAPE-0.$fc_n precondition: current $fc_n --check is green on the fixture" \
    "0|poker: current $fc_n --check: would advance" "$RC|$(printf '%s\n' "$OUT" | head -1)"
done
poke "$RFC" current 8 --check
expect_eq "SHAPE-0.8 precondition: current 8 --check refuses on the fixture on the release approval alone, the card's to ask" \
  "0:refuse|1|yes" "$(ck_said "$RC" "$OUT")|$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: REFUSED')|$(fc_has "$OUT" 'carries no approved: release line')"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_card early
expect_eq "SHAPE-0.9 precondition: AC-1.2 owed now, card.sh early settles it as the page's own decision (exit 0)" \
  "0|settles: row:AC-1.2" "$FC_RC|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -x 'settles: row:AC-1.2')"
fc_page
expect_eq "SHAPE-1 release-approval renders on the settled run (exit 0, nothing on stderr)" "0|" "$FC_RC|$FC_ERR"
expect_regex "SHAPE-2 the title names the page, the release, the head and the tasks landed" \
  "^Release approval · [^ ]+ 1\\.0\\.0 · [A-Z][a-z]+day [0-9]{1,2}:[0-9]{2} [AP]M · head $FC_H8 · 2 of 3 tasks landed\$" \
  "$(printf '%s\n' "$FC_OUT" | head -1)"
expect_eq "SHAPE-3 the sections in the prototype's order" "Bottom line|Goals|Tests|Reviews|Findings|Decisions" "$(fc_heads)"
expect_eq "SHAPE-5 Goals with none declared says so" "Goals — none declared" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^Goals')"
expect_nonempty "SHAPE-11 precondition: the page has a body to read" "$(printf '%s\n' "$FC_OUT" | sed '$d')"
expect_eq "SHAPE-11b AC-13.4 …in plain text: no markdown label" "0" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -c '\*\*')"
expect_eq "SHAPE-11c …no record path" "0" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -c 'record/')"
expect_eq "SHAPE-11d …no quotation above the reply line" "0" "$(printf '%s\n' "$FC_OUT" | sed '$d' | /usr/bin/grep -c '"')"
expect_eq "SHAPE-11e …and never the old name" "0" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -ci 'final card')"
# Columns are counted byte-wise, each glyph at its printed width: macOS awk's length() counts bytes in every locale,
# so a line with a two-byte `·` would read wider than it prints. The card folds at the shared 100-column width.
fc_cols() { LC_ALL=C awk '{ s = $0; t = s; w = length(s) - gsub(/[\200-\277]/, "", t); t = s; w -= gsub(/\357\270\217/, "", t)
  t = s; w += gsub(/[\360-\364]/, "", t); t = s; w += gsub(/\342\234\205|\342\254\234|\342\233\224|\342\235\224|\342\236\226|\342\234\226/, "", t); print w }'; }
expect_eq "SHAPE-11f-0 precondition: the column count reads a two-byte middle dot as one column" "3" "$(printf 'a\302\267b\n' | fc_cols)"
expect_eq "SHAPE-11f …every line within 100 columns" "0" "$(printf '%s\n' "$FC_OUT" | fc_cols | awk '$1 > 100' | /usr/bin/grep -c .)"
expect_eq "SHAPE-12 the page is written to the run's record, one file at the head" "release-approval-$FC_H8.md" "$(fc_pages)"
expect_eq "SHAPE-12b …opening on the page, byte for byte as printed" \
  "$FC_OUT" "$(head -n "$(printf '%s\n' "$FC_OUT" | wc -l | tr -d ' ')" "$FC_REC/release-approval-$FC_H8.md" 2>/dev/null)"
expect_eq "SHAPE-12c …its replay table one line per decision, in the page's order" \
  "approve:release approve:merge row:AC-1.2" "$(fc_keys | tr '\n' ' ' | sed 's/ $//')"
expect_contains "SHAPE-12d …each with its default, its other choice and the recommendation" \
  "release-approval/v1|dec=3|key=row:AC-1.2|default=waive AC-1.2|other=-|pick=default|choices=waive/run|why=not run on this release" "$(fc_table)"
fc_card final
expect_eq "SHAPE-13 card.sh final is gone: a usage error, nothing rendered" "64|" "$FC_RC|$FC_OUT"
expect_contains "SHAPE-13b …naming final as no row kind" "unknown row kind 'final'" "$FC_ERR"
FC_GRP="$(cd "${BIONIC_HOOKS_DIR}/.." && /usr/bin/grep -rn 'card.sh final' hooks payload skills 2>/dev/null)"
FC_GRP2="$(cd "${BIONIC_HOOKS_DIR}/.." && /usr/bin/grep -rln 'card.sh early' hooks payload 2>/dev/null)"
expect_nonempty "SHAPE-14 precondition: the grep reads the tree (card.sh early is found)" "$FC_GRP2"
expect_eq "SHAPE-14b …and no shipped file names card.sh final" "" "$FC_GRP"
FC_SK="${BIONIC_SKILLS_DIR}/canonical-sdlc"

# goals declared: each read by the one goals reader the sitrep reads
fc_plan "$FC_GOOD" '/^release: 1.0.0$/a\
goals: fast landings · one-file median under 15m (landing-report --rows) ; pages · a fresh agent answers four questions (record/reader-test.md)' fc_owed_now
fc_page --preview
printf '# reader test\n\nverdict: pass\n' > "$FC_REC/reader-test.md"
fc_page --preview
expect_eq "SHAPE-16b a reader-test record that passes flips its goal: 1 of 2 reached, the other still ❔, both in the plan's order" \
  "Goals — 1 of 2 reached|❔ fast landings|✅ pages" \
  "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^Goals')|$(fc_under Goals | awk -F' — ' '{ print $1 }' | tr '\n' '|' | sed 's/|$//')"
rm -f "$FC_REC/reader-test.md"

section "§ORDER: the card draws its decisions heaviest first, the hardest to undo before the lightest, each with a recommendation (AC-26.3; D9)"
# fails-when: the decisions come in the order they were gathered (waivers, rows, findings, approvals), so the release
# approval is the card's last ask and a criterion's waiver its first; a finding or a row still names the number it had
# before the sort; a reply by number reaches another decision than the page numbers.
# The weight, heaviest first: the merge without a whole run, the release, the merge, any other approval, a finding, a
# review's waiver, a criterion. The fixture is the unrun criterion beside the release and the merge, an open waiver of a review, and
# a finding recommended against.
fc_ordered() {  # -> each decision line's number and the word that names it, in the page's order, space-separated
  fc_under Decisions | /usr/bin/grep -E '^[0-9]+\. ' \
    | sed -E 's/^([0-9]+)\. (Release|Merge).*/\1:\2/; s/^([0-9]+)\. (The [a-z]+ review).*/\1:waiver/; s/^([0-9]+)\. (AC-[0-9.]+),.*/\1:\2/; s/^([0-9]+)\. a message could be clearer.*/\1:finding/' | paste -sd' ' -
}
fc_plan "$FC_GOOD" "" fc_owed_now
fc_owe waive:adversarial
fc_page
expect_eq "ORDER-0 precondition: the card renders over four decisions" "0|4" "$FC_RC|$(fc_keys | wc -l | tr -d ' ')"
expect_eq "ORDER-1 the replay table holds them heaviest first: the release, the merge, the waiver, the criterion" \
  "approve:release approve:merge waive:adversarial row:AC-1.2" "$(fc_keys | tr '\n' ' ' | sed 's/ $//')"
expect_eq "ORDER-1b …the page numbers them in the table's order" "1:Release 2:Merge 3:waiver 4:AC-1.2" "$(fc_ordered)"
expect_eq "ORDER-1c …each line carries its recommendation and its default" "4" \
  "$(fc_under Decisions | /usr/bin/grep -cE '^[0-9]+\. .*recommended: .*default: ')"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page --against "finding:$FC_FID"
expect_eq "ORDER-2 a finding recommended against comes after the approvals and before the criterion" \
  "approve:release approve:merge finding:$FC_FID row:AC-1.2" "$(fc_keys | tr '\n' ' ' | sed 's/ $//')"
expect_eq "ORDER-2b …the finding's line under Findings names the number the page gives its decision, 3, not the 2 it was gathered at" "1" \
  "$(fc_under Findings | /usr/bin/grep -c 'a message could be clearer (decision 3)$')"
expect_contains "ORDER-2c …and the Bottom line names the criterion's number, 4, not the 1 it was gathered at" \
  "AC-1.2 (decision 4)" "$(fc_under 'Bottom line' | fc_flat)"
expect_eq "ORDER-2d …and every one of the four is drawn with a recommendation" "4" \
  "$(fc_under Decisions | /usr/bin/grep -cE '^[0-9]+\. .*recommended: .*default: ')"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_owe waive:adversarial
fc_page --against "finding:$FC_FID"
expect_eq "ORDER-2e all five kinds at one head: the approvals, the finding, the review's waiver, the criterion" \
  "approve:release approve:merge finding:$FC_FID waive:adversarial row:AC-1.2" "$(fc_keys | tr '\n' ' ' | sed 's/ $//')"
# A reply by number reaches the decision the page numbers: 1 is the release, 2 the merge.
fc_plan "$FC_GOOD" "" fc_owed_now
fc_owe waive:adversarial
fc_page
FC_ORD_R='1 approve, 2 withhold, rest default'
fc_typed "$FC_ORD_R"
poke "$RFC" reply "$FC_ORD_R"
expect_eq "ORDER-3 a reply by number applies the release as decision 1 and withholds the merge as decision 2 (exit 0)" \
  "0|yes|" "$RC|$([ -n "$(fc_appr release)" ] && echo yes)|$(fc_appr merge)"
fc_typed "$FC_WD" "$FC_WR"

section "§TRIGGERS: a finding is a decision only on a criterion miss or a recommendation against the default (AC-13.2; D7)"
# fails-when: the carried S3 is a decision; the criterion miss is not; a finding naming the missed criterion is not
# shown awaiting that decision; a recommendation against the default does not make the finding a decision.
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page
expect_contains "TRIG-1 the criterion miss is a decision" "3. AC-1.2, not run on this release" "$(fc_under Decisions)"
expect_contains "TRIG-1b precondition: the S3 is on the page, under Findings" "  S3   a message could be clearer" "$(fc_under Findings)"
expect_contains "TRIG-1c …and the miss is the replay table's last key, behind the two approvals" "dec=3|key=row:AC-1.2|" "$(fc_table)"
expect_absent "TRIG-2 …and the carried S3 is no decision" "a message could be clearer" "$(fc_under Decisions)"
expect_absent "TRIG-2b …and no key for it in the replay table" "finding:" "$(fc_table)"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page --against "finding:$FC_FID"
expect_eq "TRIG-3 the orchestrator recommends fixing the S3: rendered (exit 0)" "0|" "$FC_RC|$FC_ERR"
expect_eq "TRIG-3d …the count says so" "Findings — 1: 1 for your decision" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^Findings')"
expect_contains "TRIG-3f …and the table picks the other choice" "key=finding:$FC_FID|default=-|other=finding-move $FC_FID fix|pick=other" "$(fc_table)"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page --against row:AC-9.9
expect_eq "TRIG-4 a recommendation naming nothing on the page is refused (exit 1), nothing written" "1|" "$FC_RC|$(fc_pages)"
expect_contains "TRIG-4b …naming the key" "row:AC-9.9" "$FC_ERR"
fc_record adversarial adversarial piece 'finding: 1 S3 off lib/x.sh:1 AC-1.2 is measured and missed'
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page
expect_contains "TRIG-5 precondition: the criterion the finding names is a decision" "AC-1.2" "$(fc_under Decisions)"
expect_absent "TRIG-5b …and is not a decision of its own" "measured and missed" "$(fc_under Decisions)"
fc_record adversarial adversarial piece "$FC_S3"
# A waiver the reply holds back is the user's answer, no: the register stores it on the waiver, which stays open and
# now waits on its review's next run, not on the user. fails-when: hooks/poker/plan.sh `reply` writes the withheld line
# and leaves the register blind (TRIG-7), or closes the waiver at the answer (TRIG-7b).
fc_ans() { bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" "${@:4}"' _ "$FC_LIB" "$RFC" "$SID" "$@" 2>/dev/null; }
fc_plan "$FC_GOOD" "" fc_owed_now
fc_owe waive:adversarial
fc_page --against waive:adversarial
expect_contains "TRIG-6 precondition: the card puts the open waiver and recommends holding it" \
  "key=waive:adversarial|default=waive adversarial|other=-|pick=other" "$(fc_table)"
expect_eq "TRIG-6a …and before the reply the waiver carries no answer" "" "$(fc_ans owed_answer_of waive:adversarial)"
poke "$RFC" reply "$FC_WR"
expect_eq "TRIG-6b reply all recommended exits 0" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_contains "TRIG-6c …holding the waiver back" "withheld: waive:adversarial" "$OUT"
expect_eq "TRIG-7 the register stores the answer on the waiver: no, and the event it waits on" "no|review adversarial re-run" \
  "$(fc_ans owed_answer_of waive:adversarial | awk -F'\t' '{ print $1 "|" $3 }')"
expect_contains "TRIG-7b …and leaves it open" "waive:adversarial" "$(fc_owed)"
expect_eq "TRIG-7c …so it waits on the review's next run, not on the user" "event review adversarial re-run" \
  "$(fc_ans ask_waits_on waive:adversarial)"

section "§NO-WAIVER: no surface offers waiving the regression (AC-7.3; D16)"
# fails-when: a regression waiver is a decision, a default, a table line or a phrase of the page; a head with no
# green whole run renders.
fc_plan "$FC_GOOD" "" fc_owed_now
fc_owe waive:regression
fc_page
expect_eq "NW-1 an open waive:regression item on the ledger: the page renders (exit 0)" "0|" "$FC_RC|$FC_ERR"
expect_contains "NW-1b precondition: the page offers a waiver, of the row" "waive AC-1.2" "$FC_OUT"
expect_eq "NW-1c …the row a decision, and a line of the replay table" "yes|yes" \
  "$(fc_has "$(fc_under Decisions)" 'AC-1.2')|$(fc_has "$(fc_table)" 'key=row:AC-1.2|')"
expect_absent "NW-2 …and never the regression's" "waive regression" "$FC_OUT"
expect_absent "NW-2b …no decision names the regression" "egression" "$(fc_under Decisions)"
expect_absent "NW-2c …and no table line" "regression" "$(fc_table)"
fc_plan "$(fc_reads "$FC_C")" "" fc_owed_now
poke "$RFC" current 7 --check
fc_page
expect_eq "NW-3b …and the page is early, not a waiver (exit 0, nothing rendered or written)" "0||" "$FC_RC|$FC_OUT|$(fc_pages)"
expect_eq "NW-3c …saying CARD-EARLY on the advance to 7, which judges the whole run" "CARD-EARLY — current 7 --check: would refuse" "$FC_ERR"
fc_plan "$(fc_floor "$FC_C" a.test.sh)
$(fc_reads "$FC_C")" "" fc_owed_now
fc_page
expect_eq "NW-4 a whole run that left a suite red: early too, on the advance to 8 (exit 0, nothing written)" \
  "0||CARD-EARLY — current 8 --check: would refuse" "$FC_RC|$(fc_pages)|$FC_ERR"
expect_absent "NW-4b …offering no waiver" "waive regression" "$FC_OUT$FC_ERR"

section "§EARLY: the page refuses CARD-EARLY on each of the three facts, and the tick says the same line (AC-1.2; D20)"
# fails-when: the page renders while a reader row is open, an owed reading is unregistered at the head, or the
# advance to 6, 7 or 8 checks red; the refusal names another reason; a writer row or an acked reader trips it.
fc_plan "$FC_GOOD"
new_roster "$RFC"
add_row "$RFC" name=w38-T13 agent_id=a013 subagent_type=bionic:critic
fc_page
expect_eq "EARLY-1 an open critic row on the roster: release-approval exits 0" "0" "$FC_RC"
expect_eq "EARLY-1b …saying CARD-EARLY and the reviewer, on stderr" "CARD-EARLY — reviewer w38-T13 open" "$FC_ERR"
expect_eq "EARLY-1c …rendering nothing and writing no page" "|" "$FC_OUT|$(fc_pages)"
fc_card early
expect_eq "EARLY-1e card.sh early answers the same fact, the same words (exit 0)" "0|CARD-EARLY — reviewer w38-T13 open" "$FC_RC|$FC_ERR"
ack_rows "$RFC" w38-T13
fc_page
expect_eq "EARLY-2 the same critic acked: the page renders (exit 0, no refusal)" "0|" "$FC_RC|$FC_ERR"
fc_plan "$FC_GOOD"
new_roster "$RFC"
add_row "$RFC" name=w38-T9 agent_id=a009 subagent_type=bionic:implementor
fc_page
expect_eq "EARLY-2b an open writer row is no reader: the page renders (exit 0)" "0|" "$FC_RC|$FC_ERR"
fc_plan "$FC_GOOD" '/structure-whole/d'
fc_page
expect_eq "EARLY-3 the whole structure reading unregistered at the head: exit 0" "0" "$FC_RC"
expect_eq "EARLY-3b …CARD-EARLY naming the question and the head" "CARD-EARLY — structure unregistered at $FC_H8" "$FC_ERR"
expect_eq "EARLY-3c …nothing rendered, no page written" "|" "$FC_OUT|$(fc_pages)"
# No Step-7 document: the header names none.
FC_NODOC='/^adrs: /d'
fc_plan "$FC_GOOD" "$FC_NODOC"
poke "$RFC" current 7 --check
expect_eq "EARLY-4 precondition: the header names no Step-7 document, so current 7 --check refuses on it" \
  "0:refuse|poker: current 7 --check: would refuse" "$(ck_said "$RC" "$OUT")|$(printf '%s\n' "$OUT" | head -1)"
expect_contains "EARLY-4a …in the Step-7 document's own words" "Step 7's document" "$OUT"
fc_page
expect_eq "EARLY-4b release-approval exits 0, CARD-EARLY with the check's own verdict line, nothing written" \
  "0|CARD-EARLY — current 7 --check: would refuse|" "$FC_RC|$FC_ERR|$(fc_pages)"
new_roster "$RFC"; forget_digest "$RFC"
poke "$RFC" tick
expect_contains "EARLY-5 the tick, an integrate row open, says the same line as advice" \
  "poker: CARD-EARLY — current 7 --check: would refuse" "$OUT"
expect_contains "EARLY-5b …beside its WAIT line for the integrate row" "poker: WAIT T3" "$OUT"
fc_plan "$FC_GOOD"
new_roster "$RFC"; forget_digest "$RFC"
poke "$RFC" tick
expect_contains "EARLY-5c on the settled run the tick still says its WAIT line" "poker: WAIT T3" "$OUT"
expect_absent "EARLY-5d …and no CARD-EARLY" "CARD-EARLY" "$OUT"
# A RED CHECK THE PAGE'S OWN DEFAULTS SETTLE IS NOT EARLY: a question whose newest reading fails is waived with the
# user's words, and the page offers it as a decision.
{ printf 'question: adversarial\nresult: fail\nscope: whole\nreviewed: %s..%s\nfindings: 1\n' "${FC_B:0:10}" "${FC_C:0:10}"
  printf 'finding: 1 S2 on lib/x.sh:1 the value is lost on a second run\nshown: 1 bash lib/x.sh; bash lib/x.sh\n\nwhat the reader found\n'
} > "$FC_REC/adversarial-fail.md"
FC_FAILR="$(fc_floor "$FC_R")
$(fc_reads "$FC_C" | sed '/adversarial-whole\.md/{s/adversarial-whole\.md/adversarial-fail.md/;s/result=pass/result=fail/;}')"
fc_plan "$FC_FAILR"
poke "$RFC" current 8 --check
expect_eq "EARLY-6 precondition: the failing adversarial reading makes current 8 --check refuse" \
  "0:refuse|yes" "$(ck_said "$RC" "$OUT")|$(printf '%s\n' "$OUT" | /usr/bin/grep -q '^review	adversarial	.*failing' && echo yes || echo no)"
fc_page
expect_eq "EARLY-6b …and yet the page renders: the waiver settles it (exit 0, no refusal)" "0|" "$FC_RC|$FC_ERR"
expect_contains "EARLY-6e …the person's waiver item opened on the ledger" "waive:adversarial" "$(fc_owed)"
poke "$RFC" reply "$FC_WD"
expect_regex "EARLY-6f reply all default writes the waiver with the reply's words" \
  "^run/v1\|ev=waiver\|question=adversarial\|head=$FC_R\|by=Dana Fixture\|said=$FC_WD\|at=[0-9T:Z-]+\$" "$(/usr/bin/grep -F '|question=adversarial|' "$FC_REC/run.log" 2>/dev/null | log_untag)"
poke "$RFC" current 8 --check
expect_eq "EARLY-6g …after which current 8 --check is green" "0:advance" "$(ck_said "$RC" "$OUT")"
fc_plan "$FC_FAILR"
printf 'release-check: bash tests/a.test.sh\n' > "$RFC/.bionic/config.yaml"
fc_page
expect_eq "EARLY-7 the failing reading beside an unheld release check no default settles: CARD-EARLY (exit 0)" \
  "0|CARD-EARLY — current 8 --check: would refuse|" "$FC_RC|$FC_ERR|$FC_OUT"
rm -f "$RFC/.bionic/config.yaml"
# THREE ROWS THE AUDITOR DID NOT CONFIRM: each proof carries the auditor's UNVERIFIABLE, so the advance to 6 takes it as a
# verdict and the advance to 8 refuses the first as unruled; the page offers all three as decisions. A proof that names
# no verdict takes the evidence review standing at the head, which here passed, so an empty cell is confirmed at 15.
fc_unconfirmed() {  # <page> -> three criteria discharged under the auditor's UNVERIFIABLE, the pending one discharged and confirmed
  awk '{ print } /^\| — \| AC-1\.2 \|/ { for (i = 3; i <= 4; i++) printf "| — | AC-1.%d | T1 | — | planted defect %d | — |\n", i, i }' \
    "$1" > "$1.new" && mv "$1.new" "$1"
  sed 's/|auditor=CONFIRMED|/|auditor=UNVERIFIABLE|/' "$FC_EV" > "$FC_EV.new" && mv "$FC_EV.new" "$FC_EV"
  printf 'run/v1|ev=proof|ac=AC-1.%s|evidence=record/generic-evidence.md|auditor=%s|at=\n' 3 UNVERIFIABLE 4 UNVERIFIABLE 2 CONFIRMED >> "$FC_EV"
}
fc_plan "$FC_GOOD" "" fc_unconfirmed
FC_CK=""; for fc_n in 6 8; do poke "$RFC" current "$fc_n" --check; FC_CK="$FC_CK$(ck_said "$RC" "$OUT") "; done
expect_eq "EARLY-8 precondition: current 6 --check is green, and current 8 --check refuses on a row the auditor has not confirmed" \
  "0:advance 0:refuse |yes" "$FC_CK|$(fc_has "$OUT" 'the auditor has not confirmed AC-1.1')"
fc_page
expect_eq "EARLY-8a …the judge's line for it, byte for byte" "bionic: commit refused — the auditor has not confirmed AC-1.1 (rule it: the auditor confirms it, the row is waived, or a T4 row carries its user's confirmation)" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -F 'AC-1.1')"
expect_eq "EARLY-8b …and the page renders (exit 0, no refusal)" "0|" "$FC_RC|$FC_ERR"
expect_eq "EARLY-8c …putting the three rows as its first decisions, AC-1.1 under Decisions" "row:AC-1.1 row:AC-1.3 row:AC-1.4|yes" \
  "$(fc_keys | /usr/bin/grep '^row:' | paste -sd' ' -)|$(fc_has "$(fc_under Decisions)" 'AC-1.1')"
expect_absent "EARLY-8d …and not the confirmed, discharged AC-1.2" "AC-1.2" "$(fc_under Decisions)"
poke "$RFC" reply "$FC_WD"
expect_eq "EARLY-8f reply all default waives the three rows" "waived waived waived" "$(fc_row AC-1.1) $(fc_row AC-1.3) $(fc_row AC-1.4)"
FC_CK=""; for fc_n in 6 7 8; do poke "$RFC" current "$fc_n" --check; FC_CK="$FC_CK$(ck_said "$RC" "$OUT") "; done
expect_eq "EARLY-8g …and current 6, 7 and 8 --check are then green" "0:advance 0:advance 0:advance " "$FC_CK"
# THE STEP-8 APPROVAL REFUSAL IS THE PAGE'S OWN: in the release order the advance to 8 refuses first on the missing
# `approved: release` line, which is decision 7 of the page, so a run whose every other fact holds renders and puts both
# approvals. (The order is a test row at Step 5 and the release's doc row; the fixture's matrix is fully confirmed.)
fc_ord() {  # <page> -> a test row T4 at Step 5, landed by hand after T1, and the pending criterion discharged and confirmed
  awk '{ print } /^\| T1 \| 4 \| build/ { print "| T4 | 5 | test | the regression | — | 30 | REQ-1 | — | — |" }' "$1" > "$1.new" && mv "$1.new" "$1"
  printf 'run/v1|ev=%s|at=\n' 'dispatch|row=T4|name=implementor' 'published|row=T4' \
    'proof|ac=AC-1.2|evidence=record/generic-evidence.md|auditor=CONFIRMED' >> "$FC_EV"
}
fc_plan "$FC_GOOD" "" fc_ord
poke "$RFC" current 8 --check
FC_CK=""; for fc_n in 6 7; do poke "$RFC" current "$fc_n" --check; FC_CK="$FC_CK$(ck_said "$RC" "$OUT") "; done
poke "$RFC" current 8 --check
expect_eq "EARLY-9 precondition: current 6 and 7 --check are green, and current 8 --check refuses (exit 0: would refuse) on the missing approval alone" \
  "0:advance 0:advance 0:refuse|1" "$FC_CK$(ck_said "$RC" "$OUT")|$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: REFUSED')"
expect_contains "EARLY-9a …naming the missing approved: release line" "carries no approved: release line" "$OUT"
fc_page
expect_eq "EARLY-9b …and the page renders (exit 0, no refusal, a page written)" "0||release-approval-$FC_H8.md" "$FC_RC|$FC_ERR|$(fc_pages)"
expect_eq "EARLY-9c …putting the release approval and the merge approval" "approve:release approve:merge" \
  "$(fc_keys | /usr/bin/grep '^approve:' | tr '\n' ' ' | sed 's/ $//')"

section "§PREVIEW: --preview renders an early run's page and records nothing"
# fails-when: the preview refuses, records a page or opens an approval item, or does not say why the run is early.
fc_plan "$FC_GOOD" '/structure-whole/d'
expect_eq "PREV-0 precondition: the page stands at 15 with no State, and the run's log is written" "15|0|yes" \
  "$(sed -n 's/^canonical_sdlc_version: //p' "$PFC")|$(/usr/bin/grep -c '^## SDLC State' "$PFC")|$([ -s "$FC_REC/run.log" ] && echo yes)"
fc_page --preview
expect_eq "PREV-1 the early run previews (exit 0, nothing on stderr)" "0|" "$FC_RC|$FC_ERR"
expect_eq "PREV-3 …every section printed" "Bottom line|Goals|Tests|Reviews|Findings|Decisions" "$(fc_heads)"
expect_eq "PREV-5 …no page written, no approval opened" "|" "$(fc_pages)|$(fc_owed | /usr/bin/grep '^approve:')"
fc_page
expect_eq "PREV-6 the same run without --preview is early (exit 0, no page)" "0|" "$FC_RC|$(fc_pages)"
fc_plan "$FC_FAILR"
fc_page --preview
expect_eq "PREV-7b …and opens no item on the person's ledger, the finding's nor the waiver's" "" "$(fc_owed)"
fc_page
expect_contains "PREV-7c the acting render of the same run opens the finding's item (the reader is not vacuous)" \
  "finding:" "$(fc_owed)"
# fails-when: an early preview with a decision in it says both that the run is not ready for decisions and that the
# user owes one now. Not ready is the card's own answer, the one the acting render refuses on, so the owed line
# follows it.
fc_plan "$FC_FAILR"
new_roster "$RFC"
add_row "$RFC" name=w38-T14 agent_id=a014 subagent_type=bionic:critic
fc_page --preview
FC_BL="$(fc_under 'Bottom line' | fc_flat)"
expect_eq "PREV-8 a failing review and an open reviewer: the preview renders, saying not ready and naming the reviewer" \
  "0|yes" "$FC_RC|$(fc_has "$FC_BL" 'Not ready for your decisions: reviewer w38-T14 open.')"
expect_eq "PREV-8b …and says the decisions are the user's once the run is ready, never that they are owed now" "yes|" \
  "$(fc_has "$FC_BL" 'Once the run is ready, you will owe ')|$(fc_has "$FC_BL" 'You owe')"
ack_rows "$RFC" w38-T14
fc_page --preview
FC_BL="$(fc_under 'Bottom line' | fc_flat)"
expect_eq "PREV-8c control: the reviewer acked, the same run is ready and the decisions owed now (PREV-8b read the same lines)" \
  "yes|yes|" \
  "$(fc_has "$FC_BL" 'Ready for your decisions')|$(fc_has "$FC_BL" 'You owe ')|$(fc_has "$FC_BL" 'Once the run is ready')"
new_roster "$RFC"

section "§ASKED: the advance's judge, asked directly, prints what the checked advance prints, and judges as the whole wall does (AC-16.3; D23)"
# fails-when: `judge <N>` asked directly prints another first line, other lines or another exit than `current <N> --check`;
# one ask of the three steps answers a step otherwise than that step asked alone; the gate the judge runs in its own shell
# prints other lines, or exits otherwise, than the whole wall (hooks/bash-walls.sh) does for the same dry commit at the
# same pending step, so the facts the judge sets by hand are not the ones the gate's own collector sets.
fc_wall_dry() {  # <step> -> FC_WALL, FC_WALL_RC: what the whole wall prints on stderr for the advance's dry commit at <step>, and its exit
  local sid="planverb-9$$" mark="$RFC/.bionic/tmp/engaged-planverb-9$$.state" repo plan
  # The advance asks from the run's physical root about the plan its binding names, so the wall is asked the same way.
  repo="$(cd "$RFC" && pwd -P)"; plan="$(cd "${PFC%/*}" && pwd -P)/${PFC##*/}"
  printf 'plan=%s\nengaged_at=2026-10-12T00:00:00Z\n' "$plan" > "$mark"
  FC_WALL="$(cd "$repo" && BIONIC_DRY_STEP="$1" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$sid" BIONIC_WALL_VERBOSE=1 \
    bash "$BIONIC_HOOKS_DIR/bash-walls.sh" 2>&1 >/dev/null <<< "$(jq -n --arg s "$sid" --arg cwd "$repo" \
      '{session_id: $s, cwd: $cwd, hook_event_name: "PreToolUse", tool_name: "Bash",
        tool_input: {command: "git commit -m current"}, tool_use_id: "toolu_planverb"}')")"
  FC_WALL_RC=$?
  rm -f "$mark"
}
fc_gate_lines() {  # <a checked advance's output> -> the lines its gate printed: below the verdict, above the advance's refusal of the dry commit
  printf '%s\n' "$1" | awk 'NR == 1 { next } index($0, "poker: REFUSED — the commit gate refused the plan with ") == 1 { exit } { print }'
}
fc_gate_rc() { printf '%s\n' "$1" | sed -n 's/^poker: REFUSED — the commit gate refused the plan with current: [0-9][ab]* (rc=\([0-9]*\)).*/\1/p'; }
fc_block() {  # <a judge's output> <step> -> the lines it printed for <step>, its closing line left out
  printf '%s\n' "$1" | awk -v n="$2" '
    index($0, "poker: judged ") == 1 { if ($3 == n) { printf "%s", b; exit } b = ""; next }
    { b = b $0 "\n" }'
}
fc_judged_rc() { printf '%s\n' "$1" | awk -v n="$2" 'index($0, "poker: judged ") == 1 && $3 == n { print $5; exit }'; }
# fc_judged_said <the code a judge's closing line gives> -> the checked advance's exit and answer for that code, as ck_said
# prints them: 0 would advance and 1 would refuse, both exiting 0; any other code is no answer, and is its own exit.
fc_judged_said() { case "$1" in 0) printf '0:advance' ;; 1) printf '0:refuse' ;; *) printf '%s:refuse' "$1" ;; esac; }
# Each world: the advance's check alone, the judge asked for that step alone, and the whole wall's dry commit at it.
fc_judge_world() {  # -> JW_ROWS: one line per step, <step> <check exit:answer> <answers equal> <first lines equal> <blocks equal>; JW_CK_<n>, JW_J_<n>, JW_RC_<n> (the judge's closing code)
  local n ck ckrc j jrc
  JW_ROWS=""
  for n in 6 7 8; do
    poke "$RFC" current "$n" --check; ck="$OUT"; ckrc="$(ck_said "$RC" "$OUT")"
    poke "$RFC" judge "$n"; j="$OUT"; jrc="$(fc_judged_rc "$OUT" "$n")"
    eval "JW_CK_$n=\"\$ck\"; JW_J_$n=\"\$j\"; JW_RC_$n=\"\$jrc\""
    JW_ROWS="$JW_ROWS$n $ckrc $([ "$ckrc" = "$(fc_judged_said "$jrc")" ] && echo same || echo differ) $([ "$(printf '%s\n' "$ck" | head -1)" = "$(printf '%s\n' "$j" | head -1)" ] && echo same || echo differ)"
    JW_ROWS="$JW_ROWS $([ "$ck" = "$(fc_block "$j" "$n")" ] && echo same || echo differ)"$'\n'
  done
}
fc_plan "$FC_GOOD" "$FC_NODOC"
fc_judge_world
expect_eq "JUDGE-1 precondition: with no Step-7 document the advance to 7 checks red through its gate, the gate's own line under the verdict" \
  "0:refuse|poker: current 7 --check: would refuse|yes" \
  "$(printf '%s\n' "$JW_ROWS" | awk '$1 == 7 { print $2 }')|$(printf '%s\n' "$JW_CK_7" | head -1)|$(fc_has "$(fc_gate_lines "$JW_CK_7")" "Step 7's document")"
expect_eq "JUDGE-1b asked directly for each step, the judge prints the first line the checked advance prints, every line of it, and its closing code is the check's answer" \
  "6 same same same|7 same same same|8 same same same" "$(printf '%s\n' "$JW_ROWS" | sed '/^$/d' | awk '{ print $1, $3, $4, $5 }' | paste -sd'|' -)"
poke "$RFC" judge 6 7 8; FC_J3="$OUT"
expect_eq "JUDGE-1c one ask of the three steps answers each as it is answered alone, block for block, closing code for closing code" \
  "same same|same same|same same" \
  "$(for n in 6 7 8; do eval "j=\"\$JW_J_$n\"; r=\"\$JW_RC_$n\""; printf '%s %s|' "$([ "$(fc_block "$FC_J3" "$n")" = "$(fc_block "$j" "$n")" ] && echo same || echo differ)" "$([ "$(fc_judged_rc "$FC_J3" "$n")" = "$r" ] && echo same || echo differ)"; done | sed 's/|$//')"
fc_wall_dry 7
expect_eq "JUDGE-2 the judge's gate prints at 7 what the whole wall prints for the dry commit at 7, line for line, with its exit" \
  "yes|$FC_WALL_RC|$FC_WALL" \
  "$(fc_has "$FC_WALL" "Step 7's document")|$(fc_gate_rc "$JW_CK_7")|$(fc_gate_lines "$JW_CK_7")"
# The criterion owed now and never run: the gate at 6 refuses with the wall's repair for a live row.
fc_plan "$FC_GOOD" "" fc_owed_now
fc_judge_world
expect_eq "JUDGE-3 precondition: a criterion owed now and never run makes the advance to 6 check red through its gate" \
  "0:refuse|yes" "$(printf '%s\n' "$JW_ROWS" | awk '$1 == 6 { print $2 }')|$(fc_has "$(fc_gate_lines "$JW_CK_6")" 'AC-1.2')"
expect_eq "JUDGE-3b …and the judge, asked directly, answers each step as the checked advance does" \
  "same same same|same same same|same same same" "$(printf '%s\n' "$JW_ROWS" | sed '/^$/d' | awk '{ print $3, $4, $5 }' | paste -sd'|' -)"
fc_wall_dry 6
expect_eq "JUDGE-3c …and its gate at 6 prints what the whole wall prints for the dry commit at 6, with its exit" \
  "$FC_WALL_RC|$FC_WALL" "$(fc_gate_rc "$JW_CK_6")|$(fc_gate_lines "$JW_CK_6")"
# The failing reading: the advance to 8 is the facts judge's, which names it; the gate at 6 and 7 reads the readings.
fc_plan "$FC_FAILR"
fc_judge_world
expect_eq "JUDGE-4 precondition: the failing adversarial reading makes the advance to 8 check red on the judge's line" \
  "0:refuse|yes" "$(printf '%s\n' "$JW_ROWS" | awk '$1 == 8 { print $2 }')|$(printf '%s\n' "$JW_CK_8" | /usr/bin/grep -q '^review	adversarial	.*failing' && echo yes)"
expect_eq "JUDGE-4b …and the judge, asked directly, answers each step as the checked advance does" \
  "same same same|same same same|same same same" "$(printf '%s\n' "$JW_ROWS" | sed '/^$/d' | awk '{ print $3, $4, $5 }' | paste -sd'|' -)"
for fc_n in 6 7; do
  fc_wall_dry "$fc_n"; eval "fc_ck=\"\$JW_CK_$fc_n\""
  expect_eq "JUDGE-4c …and at $fc_n its gate exits as the whole wall's dry commit does, printing what it prints" \
    "$FC_WALL_RC|$FC_WALL" "$( [ "$FC_WALL_RC" = 0 ] && printf '0' || fc_gate_rc "$fc_ck")|$( [ "$FC_WALL_RC" = 0 ] && printf '%s' "$FC_WALL" || fc_gate_lines "$fc_ck")"
done
# The collector's two facts the gate reads only as it is handed them: the readings' derived results, and the open debts.
fc_judge_gate() {  # <step> -> the judge's gate at <step> as `fc_wall_dry` reads the whole wall's: its exit, then its lines
  local ck
  eval "ck=\"\$JW_CK_$1\""
  if [ "$(fc_gate_rc "$ck")" = "" ]; then printf '0|'; else printf '%s|%s' "$(fc_gate_rc "$ck")" "$(fc_gate_lines "$ck")"; fi
}
fc_plan "$FC_FAILR
run/v1|ev=finding|ref=record/wave-x/adversarial-fail.md#1|to=defer|by=Dana Fixture|words=defer it to the next wave|why=the user ruled it|at=2026-10-12T12:30:00Z"
fc_judge_world
fc_wall_dry 6
expect_eq "JUDGE-5 precondition: the failing reading's one finding moved to defer, the whole wall admits the dry commit at 6 on its derived result" \
  "0|" "$FC_WALL_RC|$FC_WALL"
expect_eq "JUDGE-5b …and so does the judge's gate, the derived result handed to it as the collector hands it" \
  "0|" "$(fc_judge_gate 6)"
expect_eq "JUDGE-5c …and asked directly the judge answers each step as the checked advance does" \
  "same same same|same same same|same same same" "$(printf '%s\n' "$JW_ROWS" | sed '/^$/d' | awk '{ print $3, $4, $5 }' | paste -sd'|' -)"
fc_plan "$FC_GOOD
run/v1|ev=admitted|id=d1|row=T1|suite=a.test.sh|token=ext:gone|at=2026-10-12T14:30:00Z"
fc_judge_world
fc_wall_dry 6
expect_eq "JUDGE-6 precondition: a debt the landing declared and nothing cleared, the whole wall refuses the dry commit at 6 naming its suite" \
  "2|yes" "$FC_WALL_RC|$(fc_has "$FC_WALL" 'a.test.sh')"
expect_eq "JUDGE-6b …and the judge's gate at 6 refuses it in the same lines, the debt handed to it as the collector hands it" \
  "$FC_WALL_RC|$FC_WALL" "$(fc_judge_gate 6)"

section "§AGREE: the decisions are the owed items, the unproved rows and the findings recommended against (D7, D19)"
# fails-when: the page offers an item the record does not owe, or leaves one out. The unrun row is owed now
# (fc_owed_now), so the unproved rows are a source the card draws from.
fc_plan "$FC_GOOD" "" fc_owed_now
fc_owe approve:release; fc_owe approve:merge; fc_owe waive:structure
# A criterion is unproved unless the reader's fold has it discharged by a waiver, or by a proof the auditor confirmed.
fc_unproved_rows() { bash -c '. "$1/reader.sh" && reader_cells "$2"' _ "$FC_LIB" "$PFC" 2>/dev/null \
  | awk -F'\037' '!($2 == "discharged" && ($3 == "waiver" || $6 == "CONFIRMED")) { print "row:" $1 }'; }
fc_expected() {  # -> the keys the sources owe, sorted: owed approvals and waivers but the regression, unproved rows, against
  { fc_owed | /usr/bin/grep -E '^(approve|waive):' | /usr/bin/grep -v '^waive:regression$'
    fc_unproved_rows
    printf '%s\n' "$@"
  } | awk 'NF' | LC_ALL=C sort
}
fc_agree() {  # <record> <against key>... -> same or differs: the record's table keys against the sources'
  local r="$1"; shift
  if [ "$(awk -F'|' '/^release-approval\/v1\|dec=/ { for (i = 2; i <= NF; i++) if (index($i, "key=") == 1) print substr($i, 5) }' "$r" | LC_ALL=C sort)" \
     = "$(fc_expected "$@")" ]; then echo same; else echo differs; fi
}
expect_eq "AGREE-0 precondition: the sources owe four items (two approvals, a waiver, the row)" \
  "approve:merge approve:release row:AC-1.2 waive:structure" "$(fc_expected | tr '\n' ' ' | sed 's/ $//')"
fc_page
expect_eq "AGREE-1 release-approval renders (exit 0)" "0" "$FC_RC"
expect_eq "AGREE-2 the decisions are exactly the sources' items" "same" "$(fc_agree "$FC_REC/release-approval-$FC_H8.md")"
expect_eq "AGREE-2b …one numbered line each" "4" "$(fc_under Decisions | /usr/bin/grep -cE '^[0-9]+\. ')"
expect_eq "AGREE-2c …in the order: approvals, findings, waivers, rows, the heaviest call first" \
  "approve:release approve:merge waive:structure row:AC-1.2" "$(fc_keys | tr '\n' ' ' | sed 's/ $//')"
cp "$FC_REC/release-approval-$FC_H8.md" "$TMPROOT/fc-planted.md"
printf 'release-approval/v1|dec=5|key=approve:ship|default=approve ship|other=-|pick=default|why=-\n' >> "$TMPROOT/fc-planted.md"
expect_eq "AGREE-3 a planted extra decision goes red" "differs" "$(fc_agree "$TMPROOT/fc-planted.md")"
/usr/bin/grep -v '|key=row:AC-1.2|' "$FC_REC/release-approval-$FC_H8.md" > "$TMPROOT/fc-dropped.md"
expect_eq "AGREE-3b …and so does a dropped one" "differs" "$(fc_agree "$TMPROOT/fc-dropped.md")"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page --against "finding:$FC_FID"
expect_eq "AGREE-4 a finding recommended against joins the set" "same" "$(fc_agree "$FC_REC/release-approval-$FC_H8.md" "finding:$FC_FID")"

section "§REGISTER: the card's waivers are the run's asks, whichever session of the run raised them (AC-6.6)"
# fails-when: a waiver another session of the run raised has no decision on the card. A question failing at the head
# is settled by the card's own check whichever session holds its ask, so here the question passes at the head and only
# the run's register owes its waiver, as when a close-out preflight raised it on a failing reading at an earlier head.
FC_SID2="fc-other-session-7e7e7e7e"
fc_ask2() {  # <key> <reply> -> the item opened as the run's other session
  bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_open "$4" "fixture: $4" "$5"' _ "$FC_LIB" "$RFC" "$FC_SID2" "$1" "$2"
}
fc_owed2() { bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_list' _ "$FC_LIB" "$RFC" "$FC_SID2" 2>/dev/null | cut -f1 | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//'; }
fc_plan "$FC_GOOD"
rm -f "$RFC/.bionic/tmp/owed-$FC_SID2.state"
bind_marker "$RFC" "$PFC" "$FC_SID2"
fc_ask2 waive:structure "commit refused — structure: the newest review is result=fail; waive it with: session-poker.sh waive structure '<your reply>'"
fc_ask2 gate:fixture "poker: GATE fixture — the other session's gate act"
expect_eq "REG-0 precondition: the other session holds the waiver open, and a gate act the card does not decide" \
  "gate:fixture waive:structure" "$(fc_owed2)"
fc_page
expect_eq "REG-1 release-approval renders as this session (exit 0)" "0|" "$FC_RC|$FC_ERR"
expect_contains "REG-2 the other session's waiver is a decision on the card" "waive:structure" "$(fc_keys)"
expect_contains "REG-2b …with its replay line, waive or withhold" "|key=waive:structure|default=waive structure|" "$(fc_table)"
poke "$RFC" reply "$FC_WD"
expect_eq "REG-3 reply all default applies it (exit 0)" "0" "$RC"
expect_regex "REG-3b …writing the waiver with the reply's words" \
  "^run/v1\|ev=waiver\|question=structure\|head=$FC_R\|by=Dana Fixture\|said=$FC_WD\|at=[0-9T:Z-]+\$" "$(/usr/bin/grep -F '|question=structure|' "$FC_REC/run.log" 2>/dev/null | log_untag)"
expect_eq "REG-4 answered here, the waiver is closed for the session that raised it; its gate act stays open" \
  "gate:fixture" "$(fc_owed2)"
rm -f "$RFC/.bionic/tmp/engaged-$FC_SID2.state" "$RFC/.bionic/tmp/owed-$FC_SID2.state"
# fails-when: a run with four open finding asks and the approval owed draws "You owe 1 decision".
fc_four() {  # -> the adversarial reading carries three S1s and an S2, each the person's to rule; the merge already given
  fc_record adversarial adversarial piece "$(for n in 1 2 3 4; do printf 'finding: %s S%s off lib/x.sh:1 defect %s\nshown: %s cat lib/x.sh\n' \
    "$n" "$([ "$n" = 4 ] && echo 2 || echo 1)" "$n" "$n"; done)"
  sed -i '' 's/^findings: 1$/findings: 4/; s/^\(finding: 4 S2\) off/\1 on/' "$FC_REC/adversarial.md"
  fc_plan "$FC_GOOD
run/v1|ev=approval|key=merge|by=Dana Fixture|said=fixture|at=2026-10-12T13:30:00Z"
}
fc_uasks() {  # -> the reader's open asks that wait on the person, sorted, space-separated
  bash "${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh" "$PFC" asks | sed -n 's/.*|key=\([^|]*\)|.*/\1/p' | while IFS= read -r k; do
    [ "$(bash -c '. "$1/owed.sh"; ask_waits_on "$2" "$3" "$4"' _ "$FC_LIB" "$k" "$PFC" "$RFC")" != user ] || echo "$k"; done | LC_ALL=C sort | fc_flat
}
fc_regkeys() { fc_keys | sed '/^finding:/{s/^finding://; s/[^A-Za-z0-9._-]/:/g; s/^/finding:/;}'; }  # the table's keys, a finding's under its register key
fc_four; fc_page --preview
expect_contains "REG-5 a preview already counts the four findings the person rules and the approval" "You owe 5 decisions" "$(fc_under 'Bottom line' | fc_flat)"
fc_page
expect_eq "REG-6 the register holds four finding asks and the release approval, each waiting on the person" "5|approve:release" \
  "$(fc_uasks | wc -w | tr -d ' ')|$(fc_uasks | tr ' ' '\n' | /usr/bin/grep -v '^finding:')"
expect_contains "REG-6b …and the card owes five decisions" "You owe 5 decisions" "$(fc_under 'Bottom line' | fc_flat)"
expect_eq "REG-6c …numbering exactly the asks that wait on the person" "$(fc_uasks)" "$(fc_regkeys | LC_ALL=C sort | fc_flat)"
expect_eq "REG-6d …each finding under Findings naming its decision" "4" "$(fc_under Findings | /usr/bin/grep -cE 'defect [1-4] \(decision [2-5]\)$')"
expect_absent "REG-6e …and none of them an aside besides" "the person's: fix it" "$(fc_under 'Bottom line' | fc_flat)"
fc_record adversarial adversarial piece "$FC_S3"

section "§REPLY: all default and all recommended replay into their verbs with the user's words; anything else writes nothing"
# fails-when: a default or a recommendation is replayed into another verb or with other words; a reply that is not
# one of the two, words the user never typed, a stale page or no page at all writes a byte of the plan.
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page
expect_contains "REPLY-0 precondition: the render opened the person's approval items" "approve:release" "$(fc_owed)"
cp "$PFC" "$TMPROOT/fc-before-reply"
poke "$RFC" reply "$FC_WD"
expect_eq "REPLY-1 reply all default replays the page (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_regex "REPLY-1b approved: release, by the git user, with the reply's words" \
  "^run/v1\\|ev=approval\\|key=release\\|by=Dana Fixture(\\|head=$FC_R)?\\|said=$FC_WD(\\|why=[^|]+)?\\|at=[0-9T:Z-]+\$" "$(fc_appr release | log_untag)"
expect_regex "REPLY-1c approved: merge, the same" \
  "^run/v1\\|ev=approval\\|key=merge\\|by=Dana Fixture(\\|head=$FC_R)?\\|said=$FC_WD(\\|why=[^|]+)?\\|at=[0-9T:Z-]+\$" "$(fc_appr merge | log_untag)"
expect_eq "REPLY-1d the unproved row's status is waived" "waived" "$(fc_row AC-1.2)"
expect_eq "REPLY-1f …the discharged row is untouched" "discharged" "$(fc_row AC-1.1)"
expect_contains "REPLY-1g the record keeps the reply" "replied: " "$(cat "$FC_REC/release-approval-$FC_H8.md")"
expect_eq "REPLY-1h the reply closed the person's two approval items" "" "$(fc_owed | /usr/bin/grep '^approve:')"
fc_page
expect_eq "REPLY-2 a second render after the reply refuses nothing (exit 0)" "0|" "$FC_RC|$FC_ERR"
expect_contains "REPLY-2c …the Decisions say so" "None wait on you." "$(fc_under Decisions)"
expect_absent "REPLY-2d …offering no reply line" "Reply " "$FC_OUT"
expect_eq "REPLY-2e …and writes no second page" "release-approval-$FC_H8.md" "$(fc_pages)"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page --against approve:release
poke "$RFC" reply "$FC_WR"
expect_eq "REPLY-3 the orchestrator recommends holding the release; reply all recommended (exit 0)" "0" "$RC"
expect_eq "REPLY-3b …the release is not approved" "" "$(fc_appr release)"
expect_regex "REPLY-3c …every other recommendation applied with the user's words: the merge" \
  "^run/v1\\|ev=approval\\|key=merge\\|by=Dana Fixture(\\|head=$FC_R)?\\|said=$FC_WR(\\|why=[^|]+)?\\|at=[0-9T:Z-]+\$" "$(fc_appr merge | log_untag)"
expect_eq "REPLY-3d …the row" "waived" "$(fc_row AC-1.2)"
expect_contains "REPLY-3e …and the reply says what it held back" "withheld: approve:release" "$OUT"
expect_contains "REPLY-3f …the person's approval item stays open" "approve:release" "$(fc_owed)"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page --against "finding:$FC_FID"
poke "$RFC" reply "$FC_WR"
expect_eq "REPLY-4 the orchestrator recommends fixing the S3; reply all recommended (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_regex "REPLY-4b …the finding is moved to fix on the user's words" \
  "^run/v1\\|ev=finding\\|ref=record/wave-x/adversarial\\.md#1\\|to=fix\\|by=Dana Fixture\\|words=$FC_WR\\|session=[^|]+\\|why=" "$(/usr/bin/grep -F "|ref=$FC_FID|to=fix|" "$FC_REC/run.log" 2>/dev/null)"
expect_eq "REPLY-4c …and both approvals are stamped with the same words" \
  "2" "$(/usr/bin/grep -c "|ev=approval|.*|said=$FC_WR|" "$FC_REC/run.log")"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page --against "finding:$FC_FID"
poke "$RFC" reply "$FC_WD"
expect_eq "REPLY-5 the same page, reply all default: the finding is carried, not moved (no finding event moves it)" "0|" \
  "$RC|$(/usr/bin/grep -F "run/v1|ev=finding|ref=$FC_FID|" "$FC_REC/run.log" 2>/dev/null)"
expect_contains "REPLY-5b …the carry recorded" "applied: finding:$FC_FID carried" "$(cat "$FC_REC/release-approval-$FC_H8.md")"
fc_page --against "finding:$FC_FID"
expect_absent "REPLY-5c …and a carried finding is not put again" "a message could be clearer" "$(fc_under Decisions)"
expect_contains "REPLY-5d …it stays a line under Findings" "  S3   a message could be clearer" "$(fc_under Findings)"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_page
fc_typed "$FC_WD" "$FC_WR" 2 'ship it all now'
cp "$PFC" "$TMPROOT/fc-before"
poke "$RFC" reply 2
expect_eq "REPLY-6 a bare number: refused, exit 1, the plan byte-identical" "1|same" \
  "$RC|$(cmp -s "$TMPROOT/fc-before" "$PFC" && echo same || echo changed)"
expect_contains "REPLY-6b …naming the two replies there are" "all recommended" "$OUT"
poke "$RFC" reply 'ship it all now'
expect_eq "REPLY-7 a reply that is neither: refused, exit 1, the plan unchanged, naming the item" "1|same|yes" \
  "$RC|$(cmp -s "$TMPROOT/fc-before" "$PFC" && echo same || echo changed)|$(fc_has "$OUT" '"ship it all now" is not a decision number')"
fc_typed 'frame only'
poke "$RFC" reply "$FC_WD"
expect_eq "REPLY-8 words the user never typed: refused, exit 1, before any verb runs, saying no prompt holds them" "1|same|yes" \
  "$RC|$(cmp -s "$TMPROOT/fc-before" "$PFC" && echo same || echo changed)|$(fc_has "$OUT" 'stand in no prompt the user typed')"
said_as sdk "$RFC" "$FC_WD"; poke "$RFC" reply "$FC_WD"
expect_eq "REPLY-8b …and the same words in a prompt a program sent: refused alike, the plan byte-identical" "1|same|yes" \
  "$RC|$(cmp -s "$TMPROOT/fc-before" "$PFC" && echo same || echo changed)|$(fc_has "$OUT" 'stand in no prompt the user typed')"
fc_typed "$FC_WD" "$FC_WR"
s57_commit "$RFC" CHANGELOG.md 'a later release line' >/dev/null
poke "$RFC" reply "$FC_WD"
expect_eq "REPLY-9 the head moved since the page was rendered: refused, exit 1, the plan unchanged" "1|same" \
  "$RC|$(cmp -s "$TMPROOT/fc-before" "$PFC" && echo same || echo changed)"
expect_contains "REPLY-9b …naming the head the page was rendered at, to render it again" "was rendered at $FC_H8" "$OUT"
git -C "$RFC" reset -q --hard "$FC_R"
rm -f "$FC_REC"/release-approval-*.md
poke "$RFC" reply "$FC_WD"
expect_eq "REPLY-10 no page rendered for the run: refused, exit 1, the plan unchanged" "1|same" \
  "$RC|$(cmp -s "$TMPROOT/fc-before" "$PFC" && echo same || echo changed)"
fc_plan "$FC_GOOD" "" fc_owed_now
fc_owe waive:adversarial
fc_page
poke "$RFC" reply "$FC_WD"
expect_eq "REPLY-11 reply all default over an open waive:adversarial item exits 0" "0" "$RC"
expect_regex "REPLY-11b …writing the waiver at the working head with the reply's words" \
  "^run/v1\|ev=waiver\|question=adversarial\|head=$FC_R\|by=Dana Fixture\|said=$FC_WD\|at=[0-9T:Z-]+\$" "$(/usr/bin/grep -F '|question=adversarial|' "$FC_REC/run.log" 2>/dev/null | log_untag)"
# fails-when: after the reply the register still holds an ask the card numbered, or one waiting on the person it never
# showed. A pull request closed unmerged is an ask no reply runs (lib/line.sh `line_merge_ask_key`), so the page shows it in
# its own words and it stays the person's. A changed run's ask cannot stand here: its run is held before the page renders.
fc_four; fc_owe pr-closed:wave:01-fixture; fc_page
FC_NUMS="$(fc_regkeys)"
fc_numbered_open() { bash "${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh" "$PFC" asks | sed -n 's/.*|key=\([^|]*\)|.*/\1/p' | /usr/bin/grep -cxF "$FC_NUMS"; }
expect_eq "REPLY-12 precondition: the five numbered asks are open; the closed pull request's ask is on the page in its own words" "5|yes" \
  "$(fc_numbered_open)|$(fc_has "$(fc_under 'Bottom line' | fc_flat)" 'fixture item pr-closed:wave:01-fixture')"
poke "$RFC" reply "$FC_WR"
expect_eq "REPLY-12b reply all recommended over the four findings and the approval (exit 0)" "0" "$RC"
expect_eq "REPLY-12c …leaves open no ask the card numbered" "0" "$(fc_numbered_open)"
expect_eq "REPLY-12d …and none waiting on the person that the page did not show" "pr-closed:wave:01-fixture" "$(fc_uasks)"
expect_eq "REPLY-12e …the findings moved to fix on the reply's words" "4" "$(/usr/bin/grep -c "|ev=finding|ref=record/wave-x/adversarial.md#[1-4]|to=fix|.*|words=$FC_WR|" "$FC_REC/run.log")"
fc_record adversarial adversarial piece "$FC_S3"

section "§T4: a T4 row is read through the gate's one predicate: confirmed by you is proved, pending or a standing finding is a decision"
# fails-when: an attributed T4 row under an empty-like auditor cell is put as a decision or counted not confirmed by
# the auditor; a pending one is missing from Decisions; an attributed one under UNVERIFIABLE is counted proved.
fc_t4_rows() {  # <page> -> a third criterion, of tier T4, its proof under the auditor's FC_T4_C and confirmed by FC_T4_V
  awk '{ print } /^\| — \| AC-1\.2 \|/ { print "| — | AC-1.3 | T4 | — | the user finds the planted defect by hand | — |" }' "$1" > "$1.t4" && mv -f "$1.t4" "$1"
  case "$FC_T4_C" in [A-Z]*) FC_T4_A="|auditor=$FC_T4_C" ;; *) FC_T4_A="" ;; esac
  printf 'run/v1|ev=proof|ac=AC-1.3|evidence=record/generic-evidence.md%s|confirmed=%s|at=\n' "$FC_T4_A" "$FC_T4_V" >> "$FC_EV"
  [ "$FC_T4_V" = pending ] || printf 'run/v1|ev=approval|key=AC-1.3|by=Dana-Fixture|said=checked it by hand|at=2026-10-20\n' >> "$FC_EV"
}
fc_t4_now() { fc_owed_now "$1"; fc_t4_rows "$1"; }  # <page> -> the same, the unrun criterion owed now beside it
fc_t4() {  # <auditor cell> <user-confirmed value> [<edit>] -> PFC: FC_GOOD with a third row, discharged and T4, the unrun row owed now
  FC_T4_C="$1"; FC_T4_V="$2"
  fc_plan "$FC_GOOD" "" "${3:-fc_t4_now}"
}
fc_acc() { fc_under Tests | /usr/bin/grep 'acceptance —' | fc_flat; }  # the Tests section's acceptance line, unfolded
FC_UC='Dana-Fixture 2026-10-20 "checked it by hand"'
fc_t4 '—' "$FC_UC"
fc_page --preview
expect_contains "T4-1 an attributed T4 row under —: the acceptance line counts it proved" "2 of 3 criteria proved" "$(fc_acc)"
expect_contains "T4-1b …and says it was confirmed by you" "1 confirmed by you" "$(fc_acc)"
expect_absent "T4-1c …never not confirmed by the auditor" "not confirmed by the auditor" "$(fc_acc)"
expect_contains "T4-1d the Decisions still put the unrun row" "AC-1.2" "$(fc_under Decisions)"
expect_absent "T4-1e …and not the confirmed one" "AC-1.3" "$(fc_under Decisions)"
FC_ACC_DASH="$(fc_acc)"
expect_eq "T4-1h …the confirmation is the approval naming the criterion, as the log holds it" \
  "run/v1|ev=approval|key=AC-1.3|by=Dana-Fixture|said=checked it by hand|at=2026-10-20" "$(fc_appr AC-1.3)"
fc_t4 '—' "$FC_UC" fc_t4_rows
poke "$RFC" current 8 --check
expect_eq "T4-1i …and with the unrun row the close's, current 8 --check refuses on nothing but the release approval" \
  "0:refuse|1|yes" "$(ck_said "$RC" "$OUT")|$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: REFUSED')|$(fc_has "$OUT" 'carries no approved: release line')"
fc_t4 '-' "$FC_UC"; fc_page --preview
expect_eq "T4-1f the cell - reads as — does" "$FC_ACC_DASH" "$(fc_acc)"
fc_t4 '' "$FC_UC"; fc_page --preview
expect_eq "T4-1g …and so does the empty cell" "$FC_ACC_DASH" "$(fc_acc)"
fc_t4 '—' pending
fc_page --preview
expect_contains "T4-2 a pending T4 row is put under Decisions" "AC-1.3" "$(fc_under Decisions)"
expect_contains "T4-2b …its choice is confirm" "recommended: confirm · default: confirm" \
  "$(fc_under Decisions | /usr/bin/grep 'AC-1.3' | fc_flat)"
expect_contains "T4-2c the acceptance line says it awaits your confirmation" "1 awaiting your confirmation" "$(fc_acc)"
expect_contains "T4-2d …counting the auditor-confirmed row alone as proved" "1 of 3 criteria proved" "$(fc_acc)"
fc_t4 'UNVERIFIABLE' "$FC_UC"
fc_page --preview
expect_contains "T4-3 an attributed T4 row the auditor found UNVERIFIABLE is put under Decisions" "AC-1.3" "$(fc_under Decisions)"
expect_contains "T4-3b …with the gate's reason" "the auditor's finding stands" \
  "$(fc_under Decisions | /usr/bin/grep 'AC-1.3' | fc_flat)"
expect_contains "T4-3c …and is not counted proved" "1 of 3 criteria proved" "$(fc_acc)"
expect_contains "T4-3d …the line counts it among the auditor's" "1 not confirmed by the auditor" "$(fc_acc)"
expect_absent "T4-3e …and not as confirmed by you" "1 confirmed by you" "$(fc_acc)"

section "§CONFIRM: approve <AC> confirms a T4 row on the user's words, an approval naming it; the card offers confirm or waive and reply applies either"
# fails-when: no verb confirms a T4 row, the card's choices for a pending T4 row are waive and run, or a
# reply naming either choice leaves the row unruled.
FC_CR2=''
fc_typed "$FC_WD" "$FC_WR" 'yes'
fc_t4 '—' pending
cp "$PFC" "$TMPROOT/fc-before-cr"
poke "$RFC" approve AC-1.3 'yes'
expect_eq "CONFIRM-1 approve AC-1.3 'yes' exits 0, the plan byte-identical" "0|same" "$RC|$(cmp -s "$TMPROOT/fc-before-cr" "$PFC" && echo same || echo changed)"
[ "$RC" = 0 ] || printf '      approve said: %s\n' "$OUT"
expect_regex "CONFIRM-1b one approval names the criterion in the run's log: the git user, the words" \
  '^run/v1\|ev=approval\|key=AC-1\.3\|by=Dana Fixture\|said=yes\|at=[0-9T:Z-]+$' "$(fc_appr AC-1.3 | log_untag)"
fc_page --preview
expect_absent "CONFIRM-1e the card then reads the row as confirmed by you, no longer a decision" "AC-1.3" "$(fc_under Decisions)"
expect_contains "CONFIRM-1f …on the acceptance line" "1 confirmed by you" "$(fc_acc)"
fc_t4 '—' pending
poke "$RFC" approve AC-1.1 'yes'
expect_eq "CONFIRM-2 a T1 row: refused, exit 1, nothing appended" "1|" "$RC|$(fc_appr AC-1.1)"
expect_contains "CONFIRM-2b …naming the tier" "T1" "$OUT"
poke "$RFC" approve AC-1.3 'never typed by the user'
expect_eq "CONFIRM-3 words the user never typed: refused, exit 1, nothing appended" "1|" "$RC|$(fc_appr AC-1.3)"
poke "$RFC" approve AC-9.9 'yes'
expect_eq "CONFIRM-4 no such criterion, a name no row reads: refused, exit 1, nothing appended" "1|" "$RC|$(fc_appr AC-9.9)"
# The confirmation is owed at the merge, never at the review: with the unrun row the close's, the pending T4 row is
# the one thing the gate holds, and it holds it at 8 alone.
fc_t4 '—' pending fc_t4_rows
poke "$RFC" current 6 --check; FC_C6="$RC|$(printf '%s\n' "$OUT" | head -1)"
poke "$RFC" current 7 --check
expect_eq "CONFIRM-5 a pending T4 row: current 6 and 7 --check would advance" \
  "0|poker: current 6 --check: would advance|0|poker: current 7 --check: would advance" "$FC_C6|$RC|$(printf '%s\n' "$OUT" | head -1)"
poke "$RFC" current 8 --check
expect_eq "CONFIRM-5b …current 8 --check refuses it, naming the row" "0:refuse|1" \
  "$(ck_said "$RC" "$OUT")|$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^bionic: commit refused — .*AC-1\.3')"
expect_eq "CONFIRM-5d …in the words of the party awaited, its person, and not the auditor" "bionic: commit refused — AC-1.3 awaits its person's confirmation (it is proved; its person confirms it at release: reply <n> confirm, <n> being the decision the release approval card gives it)" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -F 'AC-1.3')"
fc_card early
expect_eq "CONFIRM-5c …and card.sh early settles it as the page's own decision (exit 0)" "0|settles: row:AC-1.3" \
  "$FC_RC|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -x 'settles: row:AC-1.3')"
fc_t4 '—' pending
fc_page
expect_eq "CONFIRM-6 the acting render of a pending T4 row exits 0" "0" "$FC_RC"
[ "$FC_RC" = 0 ] || printf '      release-approval said: %s\n' "$FC_ERR"
expect_contains "CONFIRM-6b its replay offers confirm, then waive" "|default=approve AC-1.3|other=waive AC-1.3|pick=default|choices=confirm/waive|" \
  "$(fc_table | /usr/bin/grep -F 'key=row:AC-1.3|')"
expect_absent "CONFIRM-6c …never waive and run" "choices=waive/run" "$(fc_table | /usr/bin/grep -F 'key=row:AC-1.3|')"
poke "$RFC" reply "$FC_WD"
expect_eq "CONFIRM-7 reply all default applies it (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_regex "CONFIRM-7b …approve appended the approval with the reply's words" \
  "^run/v1\\|ev=approval\\|key=AC-1\\.3\\|by=Dana Fixture\\|said=$FC_WD(\\|why=[^|]+)?\\|at=[0-9T:Z-]+\$" "$(fc_appr AC-1.3 | log_untag)"
expect_contains "CONFIRM-7c …through the page's applied: path" "applied: row:AC-1.3 approve rc=0" \
  "$(cat "$FC_REC/release-approval-$FC_H8.md")"
expect_eq "CONFIRM-7d …and the row stays discharged" "discharged" "$(fc_row AC-1.3)"
fc_t4 '—' pending
fc_page
FC_CR2="$(fc_table | awk -F'|' '/\|key=row:AC-1\.3\|/ { sub("dec=", "", $2); print $2 }') waive, rest default"
fc_typed "$FC_WD" "$FC_WR" 'yes' "$FC_CR2"
poke "$RFC" reply "$FC_CR2"
expect_eq "CONFIRM-8 reply '$FC_CR2' applies the other choice (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_eq "CONFIRM-8b …the row is waived" "waived" "$(fc_row AC-1.3)"
expect_contains "CONFIRM-8c …through waive" "applied: row:AC-1.3 waive rc=0" "$(cat "$FC_REC/release-approval-$FC_H8.md")"
expect_eq "CONFIRM-8d …and no approval confirms it, beside the release's that the same reply wrote" "yes|" \
  "$([ -n "$(fc_appr release)" ] && echo yes)|$(fc_appr AC-1.3)"
fc_typed "$FC_WD" "$FC_WR"

section "§LEGACY: a page written under the card's old name is still replied to; the alias writes the new page"
# fails-when: a record written before the rename can no longer be answered, or the alias writes a page under the old stem.
fc_plan "$FC_GOOD" "" fc_owed_now
( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" "${RN_W}-results" "$PFC" ) > "$TMPROOT/fc.out" 2> "$TMPROOT/fc.err"; LG_RC=$?
expect_eq "LEGACY-1 the old verb renders the card (exit 0), says the new name once, and writes the new stem's page" \
  "0|poker: ${RN_W}-results is now release-approval|release-approval-$FC_H8.md" "$LG_RC|$(fc_err)|$(fc_pages)"
sed -e "s#^release-approval/v1|#${RN_W}-results/v1|#" "$FC_REC/release-approval-$FC_H8.md" > "$TMPROOT/fc-old-page.md"
rm -f "$FC_REC"/release-approval-*.md
cp "$TMPROOT/fc-old-page.md" "$FC_REC/${RN_W}-results-$FC_H8.md"
expect_eq "LEGACY-2 precondition: only a page under the old stem and tag is recorded, with its replay rows" "yes|0|4" \
  "$([ "$(ls "$FC_REC" | /usr/bin/grep -c '^release-approval-')" = 0 ] && echo yes)|$(ls "$FC_REC" | /usr/bin/grep -c '^release-approval-')|$(/usr/bin/grep -c "^${RN_W}-results/v1|" "$FC_REC/${RN_W}-results-$FC_H8.md")"
cp "$PFC" "$TMPROOT/fc-before-legacy"
poke "$RFC" reply "$FC_WD"
expect_eq "LEGACY-3 reply all default over the old page replays it (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_regex "LEGACY-3b …approving the release with the reply's words" "^run/v1\\|ev=approval\\|key=release\\|by=Dana Fixture(\\|head=$FC_R)?\\|said=$FC_WD(\\|why=[^|]+)?\\|at=[0-9T:Z-]+\$" "$(fc_appr release | log_untag)"
expect_contains "LEGACY-3c …recording the reply on the old page" "replied: " "$(cat "$FC_REC/${RN_W}-results-$FC_H8.md")"
expect_eq "LEGACY-3d …and writing no page under the new stem" "0" "$(ls "$FC_REC" | /usr/bin/grep -c '^release-approval-')"
rm -f "$FC_REC/${RN_W}-results"-*.md

section "§BORN: two fix rows born of different questions' findings render the page with no re-read (AC-11.1)"
# fails-when: the page prints `CARD-EARLY — <q> unregistered` after born rows alone; the fixed findings are not
# shown fixed by their rows.
fc_record structure structure piece 'finding: 1 S3 off lib/x.sh:1 the x writer repeats the y writer'
FC_F1="$(s57_commit "$RFC" lib/x.sh 'T4: the fix the adversarial reading asked for')"
FC_F2="$(s57_commit "$RFC" lib/x.sh 'T5: the fix the structure reading asked for')"
# fc_published: hoisted to tests/release-approval.prelude.sh (release-approval-2.test.sh calls it)
{ fc_published T4 "$FC_F1"; fc_published T5 "$FC_F2"; } > "$FC_SEED"
fc_born_rows() {  # <page> -> the page with T4's and T5's Tasks rows after T2's, each dispatched
  awk '{ print } /^\| T2 \|/ { print "| T4 | 4 | build | fix the x message · born: review | — | 30 | REQ-1 | lib/x.sh | — |"
    print "| T5 | 4 | build | fix the x writer · born: review | — | 30 | REQ-1 | lib/x.sh | — |" }' "$1" > "$1.new" && mv "$1.new" "$1"
  printf 'run/v1|ev=dispatch|row=%s|name=implementor|at=\n' T4 T5 >> "$FC_EV"
}
fc_born_plan() {  # -> PFC: FC_GOOD with T4 and T5 landed, born of the adversarial and the structure finding, as task-add records it
  fc_plan "$FC_GOOD
run/v1|ev=born|row=T4|reason=review S3 off|finding=record/wave-x/adversarial.md#1|at=2026-10-12T12:45:00Z
run/v1|ev=born|row=T5|reason=review S3 off|finding=record/wave-x/structure.md#1|at=2026-10-12T12:50:00Z" "" fc_born_rows
}
fc_born_plan
expect_eq "BORN-0 precondition: the working head is T5's landing, two code commits past every reading" \
  "$FC_F2|lib/x.sh|lib/x.sh" \
  "$(git -C "$RFC" rev-parse wave/01-fixture)|$(git -C "$RFC" show --name-only --format= "$FC_F1")|$(git -C "$RFC" show --name-only --format= "$FC_F2")"
fc_page
expect_eq "BORN-1 release-approval renders past the two born rows with no re-read: exit 0, nothing on stderr" "0|" "$FC_RC|$FC_ERR"
expect_eq "BORN-1b …and writes the page at T5's landing" "release-approval-${FC_F2:0:8}.md" "$(fc_pages)"
expect_contains "BORN-1c …the two findings fixed by their rows" "Fixed by T4 and T5" "$(fc_under Findings)"
new_roster "$RFC"; forget_digest "$RFC"
poke "$RFC" tick
expect_contains "BORN-2 the tick, an integrate row open, says its WAIT line" "poker: WAIT T3" "$OUT"
expect_absent "BORN-2b …and no CARD-EARLY" "CARD-EARLY" "$OUT"
FC_F3="$(s57_commit "$RFC" lib/x.sh 'a code change no review bore')"
fc_born_plan
fc_page
expect_regex "BORN-3 the control: one code commit past the fixes that no row was born for is CARD-EARLY" \
  "^CARD-EARLY — (evidence|adversarial|structure) unregistered at ${FC_F3:0:8}\$" "$FC_ERR"
expect_eq "BORN-3b …exit 0, nothing rendered, no page written" "0||" "$FC_RC|$FC_OUT|$(fc_pages)"
git -C "$RFC" reset -q --hard "$FC_R"
rm -f "$FC_SEED" "$FC_REC"/release-approval-*.md
fc_record structure structure piece

# The merge without a whole run at the head is tests/release-approval-2.test.sh; the words as its sections leave them:
fc_typed "$FC_WD" "$FC_WR"

section "§POST: a reader row past the landed release keeps the card early until its reading is registered (AC-6.2)"
# fails-when: the card renders while a reader row placed after the landed release has no registered reading; it stays
# early, or puts a waiver, once the piece readings are registered at the fix's landing.
# The readers' rows carry no dispatch: a reader not yet launched reads pending to the reader and the fill alike. An
# active reader is one the dispatch writer launched, its event appended to the run's log after the builder.
FC_F7="$(s57_commit "$RFC" lib/x.sh 'T4: the fix after the release')"
FC_P8="${FC_F7:0:8}"
fc_published T4 "$FC_F7" > "$FC_SEED"
for fc_q in evidence adversarial structure; do
  printf 'question: %s\nresult: pass\nscope: piece\nreviewed: %s..%s\nfindings: 0\n\nwhat the reader found in the fix\n' \
    "$fc_q" "${FC_R:0:10}" "${FC_F7:0:10}" > "$FC_REC/post-$fc_q.md"
done
fc_post_read() {  # <question> -> the piece reading of the fix at its landing, as proof-add registers it
  fc_line review "$FC_F7" 2026-10-12T15:00:00Z "record/wave-x/post-$1.md" "$1" w-post pass piece
}
fc_post_rows() {  # <page> -> the fix row T4 landed past the release, readers T5 and T6 after it, not launched; the pending criterion owed now
  fc_owed_now "$1"
  awk '{ print } /^\| T2 \|/ { print "| T4 | 7 | build | the fix after the release | — | 30 | REQ-1 | lib/x.sh, .bionic/docs/record/wave-x/T4.md | — |"
    print "| T5 | 7 | review | the critic reads the fix as a piece | T4 | 20 | REQ-1 | .bionic/docs/record/wave-x/post-adversarial.md, .bionic/docs/record/wave-x/post-structure.md | — |"
    print "| T6 | 7 | review | the auditor reads the fix as a piece | T4 | 20 | REQ-1 | .bionic/docs/record/wave-x/post-evidence.md | — |" }' "$1" > "$1.new" && mv "$1.new" "$1"
  printf 'run/v1|ev=dispatch|row=T4|name=implementor|at=\n' >> "$FC_EV"
}
fc_post_plan() {  # <readers' state: pending, or active> [<proof lines>] -> PFC: FC_GOOD, the fix row T4 landed past the release, readers T5 and T6
  fc_plan "$FC_GOOD${2:+
$2}" "" fc_post_rows
  [ "$1" = active ] || return 0
  bash -c '. "$1/log.sh" && for r in T5 T6; do RUN_LOG="$2" log_append dispatch "row=$r" "name=w-$r" || exit 1; done' _ "$FC_LIB" "$FC_REC/run.log" \
    || { echo "fc_post_plan: the dispatch writer refused" >&2; exit 2; }
}
fc_post_plan pending
expect_eq "POST-0 precondition: the working head is the fix's landing, and the readers stand after the landed release row" \
  "$FC_F7|T2:landed T4:landed T5:pending T6:pending" \
  "$(git -C "$RFC" rev-parse wave/01-fixture)|$(for r in $(/usr/bin/grep -oE '^\| T[2456] ' "$PFC" | tr -d '| '); do
    printf '%s:%s\n' "$r" "$(bash "${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh" "$PFC" status "$r" | sed -n 's/^state=//p')"; done | paste -sd' ' -)"
fc_card early
expect_eq "POST-1 the readers open and unread: card.sh early is CARD-EARLY naming the first reader row (exit 0)" \
  "0|CARD-EARLY — review row T5 reads what landed after the release, and its review is not registered" "$FC_RC|$FC_ERR"
fc_page
expect_eq "POST-1b …release-approval says the same, renders nothing and writes no page" \
  "0|CARD-EARLY — review row T5 reads what landed after the release, and its review is not registered||" \
  "$FC_RC|$FC_ERR|$FC_OUT|$(fc_pages)"
fc_post_plan active "$(fc_post_read adversarial)
$(fc_post_read structure)"
fc_card early
expect_eq "POST-1c the critic's two readings registered, the auditor's not: early, naming the auditor's row T6 (exit 0)" \
  "0|CARD-EARLY — review row T6 reads what landed after the release, and its review is not registered" "$FC_RC|$FC_ERR"
fc_post_plan active "$(fc_post_read adversarial)
$(fc_post_read structure)
$(fc_post_read evidence)"
fc_card early
expect_eq "POST-2 every piece reading registered at the fix's landing, the rows still active: card.sh early holds, every check green but the unrun row owed now and the merge the fix landed past the whole run, which the page settles as its own decisions (exit 0)" "0||settles: row:AC-1.2
settles: approve:merge-unproved" "$FC_RC|$FC_ERR|$FC_OUT"
fc_page
expect_eq "POST-2b release-approval renders at the fix's landing (exit 0, nothing on stderr, the page written)" \
  "0||release-approval-$FC_P8.md" "$FC_RC|$FC_ERR|$(fc_pages)"
expect_eq "POST-2c …its decisions are the merge with no pass at the fix, the two approvals and the unrun row, no waiver of any question" "approve:merge-unproved approve:release approve:merge row:AC-1.2" \
  "$(/usr/bin/grep '^release-approval/v1|dec=' "$FC_REC/release-approval-$FC_P8.md" | awk -F'|' '{ for (i = 2; i <= NF; i++) if (index($i, "key=") == 1) printf "%s%s", (n++ ? " " : ""), substr($i, 5) }')"
git -C "$RFC" reset -q --hard "$FC_R"
rm -f "$FC_SEED" "$FC_REC"/release-approval-*.md "$FC_REC"/post-*.md

section "§HANDHOLDS: the card prints the hand-holds line from the last build landing to the card; the report runs on past it"
# The page carries one line in the counts' shape, `hand-holds: total=… · unplaced=<n>`, read over the window whose
# start is the newest published landing of a build row and whose end is the page's own replay time. The page ends
# nothing else: `landing-report --hand-holds` reads from the same start to the plan's `delivered:` time, else now, so
# an act after the card is counted by the report. fails-when: the page prints the run's total, a hand-hold before the
# last build landing counted; or the report stops at the card.
# The fixture's landing record holds the build row's queue landing at 10:00; its fill ledger a decline before it and one after.
# Each is the run's own event, a queue landing and two stops, which the builder writes into the run's log.
printf 'run/v1|ev=published|row=T1|commit=%s|kind=queue|by=-|why=-|at=2026-10-12T10:00:00Z\n' "$FC_C" > "$FC_SEED"
printf 'run/v1|ev=stop|session=fixture|turn=|current=4|state=decline|ceiling=6|width=|open=|free=|ready=%s|launched=|declined=no room|missed=0|idle=|room=|named=%s|at=2026-10-12T%s:00:00Z\n' \
  T1 T1 09 T2 T2 11 >> "$FC_SEED"
fc_plan "$FC_GOOD" "" fc_owed_now
hh_lr() {  # [flags…] -> the counts line of landing-report --hand-holds over the fixture plan, as this session
  ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" landing-report --hand-holds "$@" "$PFC" ) 2>/dev/null | /usr/bin/grep '^hand-holds: '
}
hh_page_line() {  # -> the page's hand-holds line, its fold joined back into one line
  printf '%s\n' "$FC_OUT" | awk 'f && /^ / { sub(/^ +/, ""); l = l " " $0; next } f { exit } /^hand-holds: / { f = 1; l = $0 } END { if (l != "") print l }'
}
expect_contains "HANDHOLDS-0 precondition: the report over a window opening before both declines reads both: the ledger is read" \
  "declines=2 " "$(hh_lr --since 2026-10-12T08:00:00Z)"
fc_page
expect_eq "HANDHOLDS-1 the acting render exits 0 and writes its page" "0|release-approval-$FC_H8.md" "$FC_RC|$(fc_pages)"
HH_PAGE="$(hh_page_line)"
expect_contains "HANDHOLDS-2 the page prints the windowed line: the decline after the last build landing, not the one before it" \
  "hand-holds: total=1 · by-hand=0 · stop-runs=0 · declines=1 · " "$HH_PAGE"
expect_regex "HANDHOLDS-2b …in the counts' shape, its last count the lines the window could not place" ' · unplaced=[0-9]+$' "$HH_PAGE"
HH_AT="$(/usr/bin/grep '^release-approval/v1|plan=' "$FC_REC/release-approval-$FC_H8.md" | sed 's/.*|at=\([^|]*\)|.*/\1/')"
expect_nonempty "HANDHOLDS-2c precondition: the page records its replay time" "$HH_AT"
# WINDOW-2a: waive, through the card's reply, writes the criterion's waiver event at its instant, and the window places it.
HH_T0="$(date -u -v-1H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '-1 hour' +%Y-%m-%dT%H:%M:%SZ)"
poke "$RFC" reply "$FC_WD"
expect_eq "WINDOW-2a-0 precondition: reply all default applies the row's waive (exit 0)" "0|waived" "$RC|$(fc_row AC-1.2)"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_regex "WINDOW-2a waive writes one waiver event naming the row, on the reply's words, at an ISO-UTC instant" \
  "^run/v1\\|ev=waiver\\|ac=AC-1\\.2\\|.*by=Dana Fixture\\|said=$FC_WD\\|.*at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" \
  "$(/usr/bin/grep -h '|ev=waiver|ac=AC-1.2|' "$FC_REC/run.log")"
expect_contains "WINDOW-2a-1 …a window around its time counts it" "waivers=1 " "$(hh_lr --since "$HH_T0")"
expect_contains "WINDOW-2a-2 …a window that ends before it does not" "waivers=0 " "$(hh_lr --since 2026-10-12T08:00:00Z --until "$HH_T0")"
# The act after the card is the reply's waiver, which the run's log holds as its writer appends it.
expect_eq "HANDHOLDS-3 the report read after the reply counts the page's decline and the reply's waiver after the card: the card ends nothing" \
  "$(printf '%s\n' "$HH_PAGE" | sed 's/total=1 /total=2 /; s/waivers=0 /waivers=1 /')" "$(hh_lr)"
expect_eq "HANDHOLDS-3b …and the report's ends line runs to now, printing the start alone and no page time" \
  "1|0" "$( ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" landing-report --hand-holds "$PFC" ) 2>/dev/null | /usr/bin/grep '^hand-holds window: ' | awk -v at="$HH_AT" '{ print (index($0, "until now: the run\047s log holds no delivery yet") > 0) "|" (index($0, at) > 0) }')"
expect_eq "HANDHOLDS-3c …the page's line stays one entry: it opens once" "1" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -c '^hand-holds: ')"
rm -f "$FC_SEED" "$FC_REC"/release-approval-*.md

section "§RATIO: the card prints the release check's test-ratio line once, among the facts it states about the head"
# The line is the check's own, read from the log of the plan's newest release-check proof, so the page and the check
# cannot differ. fails-when: the page lacks the line, prints it twice, differs from the check's output at the same
# head, moves when the log does not, or prints a number when no check has run.
RT_LIST="$TMPROOT/rt-names.list"; printf 'zq-ratio-entry-4417\n' > "$RT_LIST"
RT_OUT="$( cd "$RFC" && env -u BIONIC_CHECK_BASE -u BIONIC_CHECK_TREE BIONIC_CHECK_HEAD="$FC_R" bash "${BIONIC_SCRIPTS_DIR}/tests/lib/release-check.sh" "$RT_LIST" 2>&1 )"
RT_LINE="$(printf '%s\n' "$RT_OUT" | /usr/bin/grep '^test-ratio: ')"
expect_regex "RATIO-0 precondition: the real check, run at the fixture head, prints its reading, limit and room" \
  '^test-ratio: [0-9]+/[0-9]+ chars · limit [0-9]+ · room -?[0-9]+$' "$RT_LINE"
rt_log() { printf 'head=%s rc=0\n\n%s\n' "$1" "$2" > "$FC_REC/release-check-$1.log"; }   # <head> <output>
rt_plan() { fc_plan "$FC_GOOD
$(fc_line check "$1" 2026-10-12T14:00:00Z "record/wave-x/release-check-$1.log")"; }   # <head the check ran at>
rt_log "$FC_R" "$RT_OUT"
rt_plan "$FC_R"
fc_page
expect_eq "RATIO-1 the page renders and prints the line once, equal to the check's output at the same head" \
  "0|$RT_LINE|1" "$FC_RC|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^test-ratio: ')|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -c '^test-ratio: ')"
expect_eq "RATIO-2 …no section is added by it" "Bottom line|Goals|Tests|Reviews|Findings|Decisions" "$(fc_heads)"
rt_log "$FC_R" "test-ratio: 7/9"
fc_page
expect_eq "RATIO-3 a planted number in the log moves the page's line: the page quotes the check and counts nothing" \
  "test-ratio: 7/9" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^test-ratio: ')"
rt_log "$FC_R" "release-check: test-ratio: 70/9 chars · limit 11 · room -59 — tests pass 1.25 times the code at HEAD"
fc_page
expect_eq "RATIO-3b a refusal's line is read for the same reading, limit and room, and not its tail" \
  "test-ratio: 70/9 chars · limit 11 · room -59" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^test-ratio: ')"
rt_log "$FC_C" "test-ratio: 7/9"
rt_plan "$FC_C"
fc_page
expect_eq "RATIO-4 a check that ran at an earlier head says which head, so the page never states a stale count as the head's" \
  "test-ratio: 7/9 at ${FC_C:0:8}" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^test-ratio: ')"
fc_plan "$FC_GOOD"
fc_page
expect_eq "RATIO-5 with no check proof the page prints no number (it still renders)" "0|0" \
  "$FC_RC|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -c '^test-ratio: ')"
rm -f "$FC_REC"/release-check-*.log "$FC_REC"/release-approval-*.md

section "§COPIES: the card quotes the check's copies: line"
# fails-when: an approved copy the check named is missing from the page, or the page prints one it did not.
CPY_LINE="copies: 1 added since ${FC_B:0:8}, each approved: copy:0123456789ab at lib/x.sh:1 = lib/y.sh:1"
rt_log "$FC_R" "test-ratio: 7/9
$CPY_LINE"
rt_plan "$FC_R"
fc_page
expect_eq "COPIES-1 the page prints the copies: line once, after test-ratio" "0|test-ratio: 7/9|$CPY_LINE||1" \
  "$FC_RC|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -A1 '^test-ratio: ' | tr '\n' '|')|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -c '^copies: ')"
rt_log "$FC_R" "test-ratio: 7/9"
fc_page
expect_eq "COPIES-2 no copies: line in the log, none on the page" "0|1|0" \
  "$FC_RC|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -c '^test-ratio: 7/9$')|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -c '^copies: ')"
rm -f "$FC_REC"/release-check-*.log "$FC_REC"/release-approval-*.md

section "§CHECK-CHANGED: the card says when the release changes the declared release check (AC-10.2)"
# The release range is the fixture's base-sha to its head, which changes lib/x.sh and CHANGELOG.md. The check's files
# are the declared `release-check-files:`, never its command's words: a check run as tests/a.test.sh that declares
# lib/*.sh is changed by this release; one run as lib/x.sh that declares tests/a.test.sh is not. fails-when: the card
# is silent about a release that changes its check's files, or names a change to a check the release leaves alone.
cc_line() { printf '%s\n' "$FC_OUT" | /usr/bin/grep 'changes the release check'; }
printf 'release-check: bash tests/a.test.sh\nrelease-check-files: lib/*.sh\n' > "$RFC/.bionic/config.yaml"
rt_log "$FC_R" "test-ratio: 1/2"
rt_plan "$FC_R"
fc_page
expect_eq "CHECK-CHANGED-1 the page renders on a release that changes a file its check declares (exit 0, nothing on stderr)" \
  "0|" "$FC_RC|$FC_ERR"
expect_eq "CHECK-CHANGED-2 …and its Bottom line names the check's changed file, once" \
  "- This release changes the release check: lib/x.sh." "$(cc_line)"
expect_eq "CHECK-CHANGED-2b …under Bottom line" "1" "$(fc_under 'Bottom line' | /usr/bin/grep -c 'changes the release check')"
printf 'release-check: bash lib/x.sh\nrelease-check-files: tests/a.test.sh\n' > "$RFC/.bionic/config.yaml"
rt_plan "$FC_R"
fc_page
expect_eq "CHECK-CHANGED-3 a release that leaves its check alone renders with its Bottom line" "0|1" \
  "$FC_RC|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep -c '^Bottom line$')"
expect_eq "CHECK-CHANGED-3b …and says nothing of the check" "" "$(cc_line)"
rm -f "$RFC/.bionic/config.yaml" "$FC_REC"/release-check-*.log "$FC_REC"/release-approval-*.md

section "§STEP0: card.sh step0 renders the configuration card in the 1.20.0 shape, ending on its question, and owes its reply (AC-20.1, AC-20.2; D3, D23)"
# Its page is its own, written at 15 and with no step event, never fc_plan's: the configuration card is drawn before the run
# has a step to advance, and step0 asks no gate, so the version the builder carries the run to is not this card's.
{
  printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nintent: build\nrigor: double\nscale: wave\nworking-branch: wave/01-fixture\n'
  printf 'scale-recommendation: "Several rows in one session. The ask names five files."\nregression: yes\n'
  printf 'surface_type: cli-plugin\nmulti_agent: true\ndeploy_target: n/a\ncleanup_on_finish: true\nuse_worktree: false\n'
  printf 'walk: exempt\ndesign-interview: true\nmodel_plan: orchestrator=claude-fable-5-1\nseed: ideas/seed.md\n---\n'
  printf '# plan\n\n## Goal\n\nConfigure the fixture run, and nothing else.\n'
} > "$PFC"
rm -f "$RFC/.bionic/tmp/owed-$SID.state" "$FC_REC/run.log"
bind_marker "$RFC" "$PFC"
fc_card step0
expect_eq "STEP0-1 AC-20.1 card.sh step0 <plan> exits 0, nothing on stderr, under the card's title" \
  "0||Step 0 · Plan Configuration" "$FC_RC|$FC_ERR|$(printf '%s\n' "$FC_OUT" | head -1)"
expect_eq "STEP0-2 …its sections in the 1.20.0 order" "Purpose|Seed|Run|Branches|Paths|Shape|Gates|Models" \
  "$(printf '%s\n' "$FC_OUT" | sed -n 's/^  \([A-Z][A-Za-z]*\)$/\1/p' | paste -sd'|' -)"
expect_eq "STEP0-6 rendered for the session's own run, it opens the person's approve:step0 item" "approve:step0" "$(fc_owed)"
expect_eq "STEP0-7 every line of the card is within the shared 100 columns" "0" \
  "$(printf '%s\n' "$FC_OUT" | fc_cols | awk '$1 > 100' | /usr/bin/grep -c .)"

section "§CARRY: a carry the run chose is the run's ask until the release approval card's reply rules it"
# A reading's S3 on finding is deferred by the severity table and moved by no person: the run carries it. The acting
# render's disposition opens `carry:<record>#<n>`, the page records the carries it puts, and the reply that answers the
# page closes each. fails-when: the reply leaves the carry open on the run's register.
FC_CK="carry:record:wave-x:adversarial.md:1"
fc_reg() { bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_lines' _ "$FC_LIB" "$RFC" "$SID" 2>/dev/null; }
fc_record adversarial adversarial piece 'finding: 1 S3 on lib/x.sh:1 a message could be clearer'
fc_plan "$FC_GOOD"
fc_page
expect_eq "CARRY-0 precondition: the page renders (exit 0)" "0|" "$FC_RC|$FC_ERR"
expect_contains "CARRY-1 the render's disposition opens the carry on the run's register" "$FC_CK" "$(fc_owed)"
expect_contains "CARRY-2 …and the page records the carry it puts" "carried: $FC_FID" "$(cat "$FC_REC/release-approval-$FC_H8.md" 2>/dev/null)"
poke "$RFC" reply "$FC_WD"
expect_eq "CARRY-3 reply all default exits 0" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_absent "CARRY-4 the reply rules the carry: it is no longer open (CARRY-1 read it open)" "$FC_CK" "$(fc_owed)"
expect_contains "CARRY-4b …the register says the reply closed it" "|key=$FC_CK|state=closed|by=release approval reply|" "$(fc_reg)"
# A card left with no decision still carries what it shows: its page is written, so the reply that answers it rules
# the carry. fails-when: a decisionless card writes no page and its carry stays open.
FC_CK2="carry:record:wave-x:structure.md:1"
fc_record structure structure piece 'finding: 1 S3 on lib/x.sh:1 a name could be clearer'
fc_page
expect_eq "CARRY-5 precondition: after the reply the card renders with no decision (exit 0)" "0|None wait on you." "$FC_RC|$(fc_under Decisions)"
expect_contains "CARRY-5b …and its render opens the new carry on the run's register" "$FC_CK2" "$(fc_owed)"
expect_contains "CARRY-5c the decisionless card still records its page, with the carry it puts" "carried: record/wave-x/structure.md#1" \
  "$(cat "$FC_REC/release-approval-$FC_H8-2.md" 2>/dev/null)"
poke "$RFC" reply "$FC_WD"
expect_eq "CARRY-6 reply all default answers that page (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_contains "CARRY-6b …and rules its carry: the register says the reply closed it" \
  "|key=$FC_CK2|state=closed|by=release approval reply|" "$(fc_reg)"
# A finding the person defers through finding-move is answered carry on the run's register and stays open, waiting on the
# release approval card; the reply that answers the page closes it. fails-when: hooks/poker/proof.sh closes the finding at
# the ruling (CARRY-8b), or hooks/poker/plan.sh `reply` leaves the answered finding open (CARRY-10).
FC_FK="finding:record:wave-x:adversarial.md:1"
FC_DW='carry this finding to the next release'
fc_record adversarial adversarial piece $'finding: 1 S2 on lib/x.sh:1 a path could break\nshown: 1 cat lib/x.sh'
fc_plan "$FC_GOOD"
fc_owe "$FC_FK" >/dev/null 2>&1
expect_contains "CARRY-7 precondition: the person's ruling on the S2 is owed" "$FC_FK" "$(fc_owed)"
fc_typed "$FC_WD" "$FC_WR" "$FC_DW"
FC_SUM="$(cksum < "$PFC")"; FC_ST='A path could break; it is carried to the next release.'
poke "$RFC" finding-move "$FC_FID" defer "$FC_DW" 'the fix waits on the next release' "$FC_ST"
expect_eq "CARRY-8 the person's deferral is recorded (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      finding-move said: %s\n' "$OUT"
expect_eq "CARRY-8d …as one finding event of the run's log carrying its sentence, and the plan's checksum is unchanged" \
  "1|stated=$FC_ST|same" "$(/usr/bin/grep -cF "run/v1|ev=finding|ref=$FC_FID|to=defer|" "$FC_REC/run.log" 2>/dev/null)|$(/usr/bin/grep -o 'stated=[^|]*' "$FC_REC/run.log" 2>/dev/null)|$([ "$(cksum < "$PFC")" = "$FC_SUM" ] && echo same || echo changed)"
expect_contains "CARRY-8b …and the finding stays open" "$FC_FK" "$(fc_owed)"
expect_eq "CARRY-8c …answered carry, waiting on the release card" "carry|event release card" \
  "$(fc_ans owed_answer_of "$FC_FK" | cut -f1)|$(fc_ans ask_waits_on "$FC_FK")"
fc_page
expect_contains "CARRY-9 precondition: the page records the carry it puts" "carried: $FC_FID" \
  "$(cat "$FC_REC/release-approval-$FC_H8.md" 2>/dev/null)"
poke "$RFC" reply "$FC_WD"
expect_eq "CARRY-9b reply all default answers the page (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_absent "CARRY-10 the reply closes the answered finding (CARRY-8b read it open)" "$FC_FK" "$(fc_owed)"
expect_contains "CARRY-10b …the register says the reply closed it" "|key=$FC_FK|state=closed|by=release approval reply|" "$(fc_reg)"
# Five readings carry an S3 each; the log holds the registration's deferral (lib/proof.sh's line) of three. fails-when:
# the card counts five carried, says nothing of the two the records alone carry, or writes the log to make them agree.
for fc_ck in evidence:evidence:piece adversarial:adversarial:piece structure:structure:piece adversarial-whole:adversarial:whole structure-whole:structure:whole; do
  IFS=: read -r fc_n fc_q fc_s <<< "$fc_ck"; fc_record "$fc_n" "$fc_q" "$fc_s" "finding: 1 S3 off lib/x.sh:1 the $fc_n reading's wording could be clearer"; done
fc_plan "$FC_GOOD
$(for fc_n in structure adversarial-whole structure-whole; do printf 'run/v1|ev=finding|ref=record/wave-x/%s.md#1|severity=S3|reach=off|to=deferred|title=the %s wording|at=2026-10-12T12:10:00Z\n' "$fc_n" "$fc_n"; done)"
FC_CK_LOG="$(cat "$FC_REC/run.log")"; FC_CK_N="$(bash "${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh" "$PFC" findings | /usr/bin/grep -c 'to=deferred')"
fc_page --preview; FC_CK_H="$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^Findings — ')"
FC_CK_F="$(printf '%s\n' "$FC_OUT" | sed -n '/^Findings/,/^Decisions$/p' | fc_flat)"
FC_CK_ONE="$(printf '%s\n' "$FC_CK_F" | /usr/bin/grep -oE "[A-Z][^:]*no deferral in the run's log: (evidence|adversarial) #1 and (evidence|adversarial) #1")"
expect_eq "CARRY-11 the reader lists three deferrals; the card renders (exit 0) and counts five findings and the log's three carried" \
  "3|0|Findings — 5: 3 carried" "$FC_CK_N|$FC_RC|${FC_CK_H%% · *}"
expect_absent "CARRY-12 …never five carried (CARRY-11 read the same line)" "5 carried" "$FC_CK_H"
expect_eq "CARRY-13 one line names the two the records alone carry, each named once in the section" "1|1|1" \
  "$(printf '%s\n' "$FC_CK_ONE" | /usr/bin/grep -c .)|$(printf '%s\n' "$FC_CK_F" | /usr/bin/grep -oF 'evidence #1' | /usr/bin/grep -c .)|$(printf '%s\n' "$FC_CK_F" | /usr/bin/grep -oF 'adversarial #1' | /usr/bin/grep -c .)"
expect_contains "CARRY-13b …and says their standing is their records', not the log's" "by their records alone" "$FC_CK_ONE"
expect_contains "CARRY-13c …while a finding the log defers is still listed carried" "the structure reading's wording could be clearer" "$FC_CK_F"
expect_eq "CARRY-14 the render wrote no line to the log to make the counts agree" "same" "$([ "$(cat "$FC_REC/run.log")" = "$FC_CK_LOG" ] && echo same || echo changed)"
fc_record evidence evidence piece; fc_record adversarial-whole adversarial whole; fc_record structure-whole structure whole
fc_typed "$FC_WD" "$FC_WR"
fc_record structure structure piece
fc_record adversarial adversarial piece "$FC_S3"

section "§STALE: a release approval the head has moved past is put again on the card with the merge beside it, and the reply records both again"
# After a fix lands past the approved head, the advance to 8 refuses on that approval as it refuses on a missing one,
# and the card is the only place the user approves the release, so the card settles the stale approval as its own
# decision: it puts the release approval again, naming the head it was given at and what landed since, and the merge
# approval given at that earlier head beside it, so the pair is given again together; the reply writes a second
# release approval and a second merge approval at the new head, the first of each kept. An approval is
# recorded once per head.
# fails-when: the card is early on a stale approval; the renewal names neither the earlier head nor the landing; the
# stale merge approval is left off the card; the reply replaces a first line or writes no second one; current 8
# --check stays red after it; a second approval at the same head is admitted; a plan with nothing landed since its
# approval is offered a renewal.
FC_APP="$(printf 'run/v1|ev=approval|key=%s|by=Dana Fixture|head=%s|said=%s|at=2026-10-12T14:00:00Z\n' release "$FC_R" 'ship it' merge "$FC_R" 'merge it')"
fc_plan "$FC_GOOD
$FC_APP" "" fc_ord
poke "$RFC" current 8 --check
expect_eq "STALE-0 control: approved at the working head, current 8 --check is green" "0:advance" "$(ck_said "$RC" "$OUT")"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
fc_page
expect_eq "STALE-0b …and the page renders with nothing for the user to decide, no renewal among it" \
  "0||None wait on you." "$FC_RC|$FC_ERR|$(fc_under Decisions)"
FC_X="$(s57_commit "$RFC" lib/x.sh 'T5: the fix')"
FC_X8="${FC_X:0:8}"
fc_ord_t5() {  # <page> -> fc_ord's rows, and the build row T5 before T2, its landing the line's
  fc_ord "$1"; printf 'run/v1|ev=dispatch|row=T5|name=implementor|at=\n' >> "$FC_EV"
  awk '/^\| T2 \| 7 \| doc/ { print "| T5 | 4 | build | the fix | — | 30 | REQ-1 | lib/x.sh | — |" } { print }' "$1" > "$1.new" && mv "$1.new" "$1"
}
printf 'run/v1|ev=published|row=T5|branch=wt/fix|head=%s|commit=%s|at=2026-10-12T15:00:00Z\n' "$FC_X" "$FC_X" > "$FC_SEED"
fc_plan "$(fc_floor "$FC_X")
$(fc_reads "$FC_X")
$FC_APP" "" fc_ord_t5
FC_CK=""; for fc_n in 6 7; do poke "$RFC" current "$fc_n" --check; FC_CK="$FC_CK$(ck_said "$RC" "$OUT") "; done
poke "$RFC" current 8 --check
expect_eq "STALE-1 precondition: a fix landed past the approval; current 6 and 7 --check are green, current 8 --check refuses" \
  "0:advance 0:advance 0:refuse" "$FC_CK$(ck_said "$RC" "$OUT")"
expect_contains "STALE-1b …on the approval alone, naming the head the user approved" \
  "is not the head the user approved for release, ${FC_R:0:12}" "$OUT"
fc_page
expect_eq "STALE-2 the page renders at the new head (exit 0, no refusal, its page written)" \
  "0||release-approval-$FC_X8.md" "$FC_RC|$FC_ERR|$(cd "$FC_REC" && ls release-approval-"$FC_X8"*.md 2>/dev/null)"
expect_eq "STALE-2b …putting the release approval again, and the merge approval given at the same earlier head beside it" "approve:release approve:merge" \
  "$(/usr/bin/grep '^release-approval/v1|dec=' "$FC_REC/release-approval-$FC_X8.md" 2>/dev/null \
    | awk -F'|' '{ for (i = 2; i <= NF; i++) if (index($i, "key=") == 1) print substr($i, 5) }' | tr '\n' ' ' | sed 's/ $//')"
FC_DEC="$(fc_under Decisions | fc_flat)"
expect_contains "STALE-2c …the decision names the head the approval was given at" "approved at $FC_H8" "$FC_DEC"
expect_contains "STALE-2d …and what landed since" "1 commit landed since (T5)" "$FC_DEC"
expect_contains "STALE-2f …the merge decision says it is asked again at this head" "Merge into main again at this head: approved at $FC_H8" "$FC_DEC"
expect_contains "STALE-2e …the person's approval item opened on the ledger" "approve:release" "$(fc_owed)"
poke "$RFC" reply "$FC_WR"
expect_eq "STALE-3 reply all recommended replays the renewal (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      reply said: %s\n' "$OUT"
expect_eq "STALE-3b …a second approved: release line at the new head, beside the first" "2|$FC_R|$FC_X" \
  "$(fc_appr release | grep -c .)|$(fc_appr release | sed -n 's/.*head=\([0-9a-f]*\).*/\1/p' | paste -sd'|' -)"
expect_regex "STALE-3c …the new line with the reply's words" \
  "^run/v1\\|ev=approval\\|key=release\\|by=Dana Fixture\\|head=$FC_X\\|said=$FC_WR(\\|why=[^|]+)?\\|at=[0-9T:Z-]+\$" "$(fc_appr release | tail -1 | log_untag)"
expect_eq "STALE-3d …and a second approved: merge line at the new head, beside the first" "2|$FC_R|$FC_X" \
  "$(fc_appr merge | grep -c .)|$(fc_appr merge | sed -n 's/.*head=\([0-9a-f]*\).*/\1/p' | paste -sd'|' -)"
poke "$RFC" current 8 --check
expect_eq "STALE-4 …after which current 8 --check is green at the new head" "0:advance" "$(ck_said "$RC" "$OUT")"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
cp "$PFC" "$TMPROOT/fc-before-again"
poke "$RFC" approve release 'ship it again'
expect_eq "STALE-5 a third approval at the head the newest line names: refused, the plan byte-identical" "1|same" \
  "$RC|$(cmp -s "$TMPROOT/fc-before-again" "$PFC" && echo same || echo changed)"
expect_contains "STALE-5b …an approval is recorded once at a head" "recorded once" "$OUT"
rm -f "$FC_SEED"
git -C "$RFC" reset -q --hard "$FC_R"

section "§STALE-NAME: an approval of any name the head has moved past is given again at the new head, beside the first"
# Stale is a head: an approval whose recorded head is not the working head is given again by `approve`, whatever its
# name, and the second line stands beside the first. At the head the newest line names it is refused, as release is.
# fails-when: a second `approve step4` at a new head is refused as already recorded, or replaces the first line; a
# second at the head the newest line names is admitted.
FC_SN_ORD='s/^\(| T3 | 8 | integrate | merge into main | approval:merge\) |/\1, approval:step4 |/'
fc_plan "$FC_GOOD" "$FC_SN_ORD"
fc_sn_heads() { fc_appr step4 | sed -n 's/.*head=\([0-9a-f]*\).*/\1/p' | paste -sd'|' -; }
said_as typed "$RFC" 'go ahead' 'go ahead again'; poke "$RFC" approve step4 'go ahead'
expect_eq "SN-0 setup: the first approve step4 is recorded at the head (exit 0)" "0|$FC_R" "$RC|$(fc_sn_heads)"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
FC_X="$(s57_commit "$RFC" lib/x.sh 'T5: the fix')"
poke "$RFC" approve step4 'go ahead again'
expect_eq "SN-1 approve step4 at a new head is given again (exit 0): a second line at the new head, beside the first" \
  "0|$FC_R|$FC_X" "$RC|$(fc_sn_heads)"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_regex "SN-1b …the new line with the reply's words" \
  "^run/v1\\|ev=approval\\|key=step4\\|by=Dana Fixture\\|head=$FC_X\\|said=go ahead again(\\|why=[^|]+)?\\|at=[0-9T:Z-]+\$" "$(fc_appr step4 | tail -1 | log_untag)"
cp "$PFC" "$TMPROOT/fc-before-sn"
poke "$RFC" approve step4 'and once more'
expect_eq "SN-2 a third at the head the newest line names: refused, the plan byte-identical" "1|same" \
  "$RC|$(cmp -s "$TMPROOT/fc-before-sn" "$PFC" && echo same || echo changed)"
expect_contains "SN-2b …recorded once at a head" "recorded once" "$OUT"
git -C "$RFC" reset -q --hard "$FC_R"

section "§OWED-LATER: a row owed at a later step is neither proved nor a decision; the card lists it as owed by the close"
# A criterion is owed at the step whose task proves it, and the card reads a row through the gate's own predicate
# (walls.sh `matrix_row_deferred`). A pending row whose task is the close row is owed by the close, so the card puts no
# decision on it and its reply cannot waive it; the acceptance line names it. FIXTURE FIDELITY: FC_GOOD's plan with a
# close row (step 9) and a third criterion pending under it, as a planner writes them.
# fails-when: the row owed by the close is put under Decisions or opened as row:<AC>, or the line does not name it, or a
# row whose task is a Step-4 row is let off the card. The fixture's pending criterion is owed now (fc_owed_now), the unrun row beside it.
fc_ol_rows() {  # <page> -> the close row T4 (step 9), and a third criterion, pending, whose task is FC_OL_TASK
  fc_owed_now "$1"
  awk '
    { print }
    /^\| T3 \| 8 \| integrate/ { print "| T4 | 9 | close | close-out, continuation.md | — | 10 | REQ-1 | .bionic/docs/record/wave-x/continuation.md | — |" }
    /^\| — \| AC-1\.2 \|/ { print "| — | AC-1.3 | T3 | T3 — `bash payload/hooks/session-poker.sh landing-report --hand-holds` at the close → `total=0` | the close reads above zero | " ENVIRON["FC_OL_TASK"] " |" }' \
    "$1" > "$1.ol" && mv -f "$1.ol" "$1"
  printf 'run/v1|ev=dispatch|row=T4|name=orchestrator|at=\n' >> "$FC_EV"
}
fc_owed_later() {  # <task value> -> PFC: FC_GOOD with T4 (step 9, close) and a third row (T3, pending) whose task is <task value>
  FC_OL_TASK="$1"; export FC_OL_TASK
  fc_plan "$FC_GOOD" "" fc_ol_rows
}
fc_owed_later T4
fc_page --preview
expect_contains "OL-1 precondition: the Decisions still put the unrun row AC-1.2" "AC-1.2" "$(fc_under Decisions)"
expect_absent "OL-1b …and not the row the close owes" "AC-1.3" "$(fc_under Decisions)"
expect_contains "OL-2 the acceptance line names it owed by the close" "1 owed by the close" "$(fc_acc)"
expect_contains "OL-2b …and counts the three criteria" "1 of 3 criteria proved" "$(fc_acc)"
fc_page
expect_eq "OL-3 the recorded page opens row:AC-1.2 and no row:AC-1.3" "row:AC-1.2|" \
  "$(fc_keys | /usr/bin/grep '^row:' | paste -sd'|' -)|$(fc_keys | /usr/bin/grep -x 'row:AC-1.3')"
fc_owed_later T1
fc_page --preview
expect_contains "OL-4 control: the same row whose task is the Step-4 row is put under Decisions" "AC-1.3" "$(fc_under Decisions)"
expect_absent "OL-4b …and the line names nothing owed by the close" "owed by the close" "$(fc_acc)"
# fails-when: the bottom line reads "Every criterion is proved or waived by you." while the reader answers the row owed
# by the close as pending, or it does not name that row as owed, beside a criterion not proved or beside one waived.
fc_owed_later T4
fc_page --preview; FC_OL_BL="$(fc_under 'Bottom line' | fc_flat)"
expect_contains "OL-5 beside a criterion not proved, the bottom line names the row owed by the close" "1 criterion owed by the close: AC-1.3." "$FC_OL_BL"
fc_plan "$FC_GOOD
run/v1|ev=waiver|ac=AC-1.2|evidence=record/generic-evidence.md|by=Dana Fixture|said=waive AC-1.2|at=2026-10-12T13:30:00Z" "" fc_ol_rows
fc_page --preview; FC_OL_BL="$(fc_under 'Bottom line' | fc_flat)"
expect_eq "OL-6 precondition: AC-1.2 waived, AC-1.3 owed by the close, and the reader answers AC-1.3 pending" \
  "0|1 waived by you, 1 owed by the close|waived|pending" "$FC_RC|$(fc_acc | sed 's/^.*; //')|$(fc_row AC-1.2)|$(fc_row AC-1.3)"
expect_contains "OL-6b the bottom line names the criterion owed by the close" "1 criterion owed by the close: AC-1.3." "$FC_OL_BL"
expect_contains "OL-6c …and says the others are proved or waived" "Every other criterion is proved or waived by you." "$FC_OL_BL"
expect_absent "OL-6d …never that every criterion is (OL-6b read the same line)" "Every criterion is proved or waived by you." "$FC_OL_BL"

section "§GOALS-REFUSE: the card refuses to render over criteria that map to no requirement, and renders once the Requirement cell names it"
# fails-when: the card prints `Goals — 0 of N reached` over criteria no theme reads (no Requirement cell, no dotted id), the
# refusal names neither the criteria nor how many, or the page with the cells written is still refused.
# FC_GOOD's plan with lib/plan-fixture.sh's themes, their Requirement cells blank; each read is --preview, so the two
# reads differ by the cells alone.
fc_gr_cells() {  # <REQ-n or —>... -> the three themed criteria's Requirement cells in the page, in order
  awk -v m="$*" 'BEGIN { split(m, r, " ") } /^\| [^|]* \| x \| AC-1(68|69|70) \|/ { sub(/^\| [^|]* /, "| " r[++i] " ") } { print }' "$PFC" > "$PFC.n" \
    && mv "$PFC.n" "$PFC"
}
fc_plan "$FC_GOOD"; plan_fixture_themes "$PFC" discharged discharged pending; fc_gr_cells — — —
FC_GR_REQ="$(bash -c '. "$1/run.sh"; . "$1/plan.sh"; plan_requirements_file "$2"' _ "$FC_LIB" "$PFC")"
fc_page --preview
expect_eq "GR-1 over three criteria with no Requirement cell and no dotted id the card is refused (exit 1), no page printed, none written; the plan reads two themes" \
  "1|||2" "$FC_RC|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^Goals')|$(fc_pages)|$(/usr/bin/grep -c '^## The ' "$FC_GR_REQ")"
expect_contains "GR-1b …saying how many criteria map to no requirement" "release-approval refused — 3 criteria map to no requirement" "$FC_ERR"
expect_contains "GR-1c …naming them and the act that maps one, the Requirement cell of its Test design row" \
  "Requirement cell of its row under ## Test design (AC-168, AC-169, AC-170)" "$FC_ERR"
expect_absent "GR-1d …and no serves: line, which no page at 15 holds" "serves:" "$FC_ERR"
fc_gr_cells REQ-1 REQ-1 REQ-2
RC=0; FC_GR_N="$(/usr/bin/grep -c '^| REQ-[12] | x | AC-1' "$PFC")"
fc_page --preview
expect_eq "GR-3 with the Requirement cells written (three) the same plan renders (exit 0): one theme of two reached, each its own criteria's count" \
  "0|3|0|Goals — 1 of 2 reached|The card reads true — 2 of 2 criteria discharged, none open|The gate admits the work — 0 of 1 criteria discharged, open: REQ-2" \
  "$RC|$FC_GR_N|$FC_RC|$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^Goals')|$(fc_under Goals | sed 's/^[^ ]* //' | paste -sd'|' -)"
rm -f "$FC_GR_REQ"

section "§JUDGE: the card's Tests line names the judge and whose word set it"
# A judge event at C, the person's word that C's copy of the check judges what lands after it. fails-when: the line
# names no judge, or not whose word set it.
printf 'release-check: bash tests/a.test.sh\n' > "$RFC/.bionic/config.yaml"
rt_log "$FC_R" "test-ratio: 1/2"
rt_plan "$FC_R"
fc_page
expect_eq "JW-0 with no word the line is the check's alone" "test-ratio: 1/2" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^test-ratio: ')"
fc_plan "$FC_GOOD
$(fc_line check "$FC_R" 2026-10-12T14:00:00Z "record/wave-x/release-check-$FC_R.log")
run/v1|ev=approval|key=judge|by=Dana Fixture|head=$FC_C|said=the new check judges from here|session=$SID|at=2026-10-12T13:30:00Z"
fc_page
expect_contains "JW-1 with one, the Tests line names the judge and whose word set it" \
  "· judged by ${FC_C:0:8}, set by Dana Fixture's word \"the new check judges from here\"" "$(printf '%s\n' "$FC_OUT" | /usr/bin/grep '^test-ratio: ')"
rm -f "$RFC/.bionic/config.yaml" "$FC_REC"/release-check-*.log "$FC_REC"/release-approval-*.md

section "§OWN-ROWS: the card lists each row made on the orchestrator's own call"
# A row born on the orchestrator's own call is one born event with reason=own, as `task-add --born own` writes it, and the
# run's so-far line, which the card prints, names it. FIXTURE FIDELITY: FC_GOOD's plan with a fourth row, its cell tagged
# as the edit writes it, and the event in the log. fails-when: the card does not list the row.
fc_own_row() {  # <page> -> the page with T4, a build row born on the orchestrator's own call
  awk '{ print } /^\| T3 \| 8 \| integrate/ { print "| T4 | 4 | build | Fix the x writer. The defect is gone. · born: own | — | 30 | REQ-1 | lib/x.sh | — |" }' \
    "$1" > "$1.own" && mv -f "$1.own" "$1"
}
fc_sofar() {  # -> the page's so-far line, its fold joined back into one line
  printf '%s\n' "$FC_OUT" | awk 'f && /^ / { sub(/^ +/, ""); l = l " " $0; next } f { exit } /^run\.so-far: / { f = 1; l = $0 } END { if (l != "") print l }'
}
fc_plan "$FC_GOOD"
fc_page --preview
expect_nonempty "OWN-ROWS-0 precondition: with no own-call row the card prints its so-far line" "$(fc_sofar)"
expect_absent "OWN-ROWS-0b …and lists no row on the orchestrator's own call" "own call" "$(fc_sofar)"
fc_plan "$FC_GOOD
run/v1|ev=born|row=T4|reason=own|by=orchestrator|at=2026-10-12T13:40:00Z" "" fc_own_row
fc_page --preview
expect_eq "OWN-ROWS-1 the card renders (exit 0) and its so-far line lists the row as made on the orchestrator's own call" \
  "0|yes" "$FC_RC|$(fc_has "$(fc_sofar)" "1 row made on the orchestrator's own call: T4")"

section "§AGAINST-ANY: --against takes any row or criterion of the run, and the card's bottom line says withhold and fix first"
# FC_GOOD's first criterion is proved and puts no decision, and its first row has landed. fails-when: --against a proved criterion or a
# row is refused because the card holds no decision of it, or the bottom line still recommends the approvals.
fc_plan "$FC_GOOD"
fc_page --preview
FC_AA_BL="$(fc_under 'Bottom line' | fc_flat)"
expect_contains "AGAINST-ANY-0 precondition: with no recommendation against, the bottom line recommends the approvals" "Recommended: " "$FC_AA_BL"
expect_absent "AGAINST-ANY-0b …and says no withhold" "withhold" "$FC_AA_BL"
expect_absent "AGAINST-ANY-0c …and AC-1.1, proved, is no decision" "AC-1.1" "$(fc_under Decisions)"
fc_plan "$FC_GOOD"
fc_page --against row:AC-1.1
FC_AA_BL="$(fc_under 'Bottom line' | fc_flat)"
expect_eq "AGAINST-ANY-1 --against a proved criterion is taken: the acting render exits 0 and writes its page" \
  "0|release-approval-$FC_H8.md" "$FC_RC|$(fc_pages)"
expect_contains "AGAINST-ANY-1b …and the bottom line says withhold and fix it first, then holds the merge" "Recommended: withhold the release and fix AC-1.1 first, hold the merge." "$FC_AA_BL"
expect_contains "AGAINST-ANY-1c …the release's decision recommends withholding it" "key=approve:release|default=approve release|other=-|pick=other" "$(fc_table)"
expect_contains "AGAINST-ANY-1d …and so does the merge's" "key=approve:merge|default=approve merge|other=-|pick=other" "$(fc_table)"
fc_plan "$FC_GOOD"
fc_page --preview --against row:T1 --against row:AC-1.1
expect_eq "AGAINST-ANY-2 --against a row of the plan is taken too, both named once" "0|yes" \
  "$FC_RC|$(fc_has "$(fc_under 'Bottom line' | fc_flat)" "withhold the release and fix T1 and AC-1.1 first")"
fc_plan "$FC_GOOD"
fc_page --preview --against row:T9
expect_eq "AGAINST-ANY-3 a key naming no row or criterion of the run is still refused (exit 1)" "1|yes" "$FC_RC|$(fc_has "$FC_ERR" "row:T9")"
rm -f "$FC_REC"/release-approval-*.md

finish
