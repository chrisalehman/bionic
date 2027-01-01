#!/bin/bash
# tests/proof-at-head.test.sh — the full pass's state printed once: proof.sh `proof_whole_text`.
# Holds: green is content: a head past F whose commits moved no code (by the judge's cover basis) has F in its place, marked green; every surface prints it from the one printer.
# §ONE   a red run at F, two landings greening its reds: the card and the scorecard print `no whole run at <H8>: in its place …`
#        naming each red's landing and close-out refuses naming the follower; a green run at F with two docs commits past it:
#        the three surfaces print one state, and a close-out copy printing green splits them
# §PROSE-PAST a commit of the release's own documents past a green run leaves it proven with no check, one of code does not and its
#        card names the follower in place of the release's ask
# §GREEN-AT a green run at F, one landing its suite proved past it: F in its place, 1 landing since, never red; the newest run
#        off the head's history is passed over by the head's state, the card and a task alike; an unproved landing is
#        named, not red; a judge that gives no answer refuses the release
# §LOG   a review reading, a regression proof and an approval the run's log alone holds are read by the judge and the
#        proof readers, which ask the reader; a proof written between two reads in one process is read by the second;
#        an inherited suite is read from the log alone, two at one head as two; the base is the header's
# §KEEP  nothing is kept beside the copy and every caller is served from the log; a leftover answers none; a failed fold is kept nowhere
# §HEAD  the reader's head-proof over a whole run and two landings: the run, each landing and its suites, the state
# §ONE-RESULT each reader of a review takes the result its findings stand at, whatever word the reviewer wrote
# §IFS   under a tab as the caller's only separator the fold's key still covers the log, and a rating and a verdict read
#        as they do under the default
# §EXISTING-TEST a criterion naming a section the whole run at a proven version read green is met from its log, with
#        nothing registered; one to be written there, or of a file the run never read, waits; a corrected section
#        counts once the evidence review names it, and the release's facts list it
# §CRITERION-RECORD a record of one criterion, its figures compared with the approved target, meets that one alone; each
#        bad record is refused with its own reason; no record, waiver or walk meets one a review refuted
# §PROVEN-READ the version the follower names proven is read off the one list of whole runs, inherited reds out
# §LOAD  an open debt reads the same whether the record's fields were loaded before proof.sh or not
# Fixture fidelity: close-out's own project at Step 8; `pah_world` lays the proof and landings as the real writers do.
# Anti-vacuity: each extractor is shown non-empty first.
# Usage: bash tests/proof-at-head.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/close-out.prelude.sh"

PAH_LIB="$REPO_ROOT/payload/scripts/lib"
PAH_POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
pah_fn() { local l="$1"; shift; bash -c '. "$1/roots.sh" && . "$1/proof.sh" && shift && "$@"' _ "$l" "$@" 2>/dev/null; }  # <lib> <function> [<arg>...] -> its output and exit

. "$(dirname "$0")/lib/proof-at-head-world.sh" || { echo "proof-at-head.test.sh: cannot load lib/proof-at-head-world.sh"; exit 1; }

# pah_card_mark <print> -> the mark before `whole suite: ` on the release approval's regression line.
pah_card_mark() { printf '%s\n' "$1" | awk '{ i = index($0, " whole suite: ") } i { s = substr($0, 1, i - 1); sub(/^regression: /, "", s); print s; exit }'; }

# pah_one <state>... -> `one: <state>` when every surface printed the same state, else `split: <each>`.
pah_one() {
  local s
  for s; do [ -n "$s" ] && [ "$s" = "$1" ] || { printf 'split: %s\n' "$*"; return 0; }; done
  printf 'one: %s\n' "$1"
}

PAH_OWED="notify.test.sh,rehearsal-failed-review.test.sh,shell-lint.test.sh,sitrep.test.sh"

section "§ONE: the card, the scorecard and the continuation print one state of the full pass over one run"
# fails-when: one surface computes its own answer, so over a red whole run with two landings green on its reds since the
# card and the scorecard part, or either reads those reds closed; or the landings since the run go uncounted.
pah_world one "$PAH_OWED" 2
P1="$PAH_P"; P1_PLAN="$PAH_PLAN"; P1_F="$PAH_F"; P1_H="$PAH_H"
expect_eq "ONE-0 precondition: the working head is two first-parent commits past the whole run's head, and the judge reads every red of that run owed" \
  "2|owed	$PAH_OWED" \
  "$(fixture_git "$P1" rev-list --first-parent --count "$P1_F..$P1_H")|$(pah_fn "$PAH_LIB" proof_state "$P1_PLAN" "$P1")"
( in_fixture "$P1" || exit 1; bound_marker "$P1" pah-one-card "$P1_PLAN" )
pah_poke "$P1" pah-one-card release-approval --preview "$P1_PLAN"
P1_CARD="$PAH_OUT"; P1_CARD_RC="$PAH_RC"
pah_poke "$P1" pah-one-card landing-report --scorecard "$P1_PLAN"
P1_SCORE="$PAH_OUT"; P1_SCORE_RC="$PAH_RC"
run_close_as pah-one-close "$P1" run
P1_CLOSE_RC="$CO_RC"
expect_eq "ONE-1 precondition: the card renders and the scorecard prints (exit 0 each), and close-out refuses (exit 2), naming the fix row the red owes" "0|0|2|yes" \
  "$P1_CARD_RC|$P1_SCORE_RC|$P1_CLOSE_RC|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -q 'needs: the pass — a fix row for ' && echo yes)"
expect_nonempty "ONE-2 precondition: the card's state is read off its whole-suite line" "$(pah_card_state "$P1_CARD")"
expect_nonempty "ONE-3 precondition: the scorecard's state is read off its correctness line" "$(pah_score_state "$P1_SCORE")"
P1_WANT="no whole run at ${P1_H:0:8}: in its place ?/? at ${P1_F:0:8}, 2 landings since; red there: notify.test.sh not since; rehearsal-failed-review.test.sh not since; shell-lint.test.sh not since; sitrep.test.sh not since"
expect_eq "ONE-5 the card and the scorecard print one state: the run at F in the head's place, each of its reds not since, though both landings were green on them" \
  "one: $P1_WANT" \
  "$(pah_one "$(pah_card_state "$P1_CARD" | sed 's/ · needs: .*//')" "$(pah_score_state "$P1_SCORE")")"
expect_eq "ONE-6 …and the card marks it red, as ONE-16 marks a covered one green" "✖️" "$(pah_card_mark "$P1_CARD")"



# pah_past <spec>... -> PAH_H: a commit on the working branch per <spec> (its paths, comma-joined), then the merge.
pah_past() {
  local spec f
  for spec in "$@"; do
    for f in ${spec//,/ }; do mkdir -p "$(dirname "$PAH_P-wave/$f")"; printf '%s\n' "$spec" >> "$PAH_P-wave/$f"; fixture_git "$PAH_P-wave" add "$f" || return 1; done
    fixture_git "$PAH_P-wave" commit -qm "past F: $spec" || return 1
  done
  PAH_H="$(fixture_git "$PAH_P" rev-parse wave/01-fixture)"; fixture_git "$PAH_P" merge -q --no-ff -m "merge wave" wave/01-fixture >/dev/null 2>&1
}
pah_whole() { pah_fn "${1:-$PAH_LIB}" proof_whole_text "$PAH_PLAN" "$PAH_P"; }  # [<lib>] -> the printer's line
pah_cover() { pah_fn "$1" facts_cover "$P3_PLAN" "$P3_F" "$P3_H" | awk '{ printf "%s%s %s", (NR > 1 ? "|" : ""), $1, $3 }'; }  # <lib> -> each basis F..H
# fails-when: green only at F itself, so two docs commits past it read red, the card asks the merge, close-out refuses.
pah_world past-docs "" 0
P3="$PAH_P"; P3_F="$PAH_F"
expect_eq "ONE-11 precondition: a green whole run at the working head reads green at it, its log's count unread" "green at ${P3_F:0:8}, ?/?" "$(pah_whole)"
pah_past README.md docs/notes.md
P3_PLAN="$PAH_PLAN"; P3_H="$PAH_H"; P3_WANT="no whole run at ${P3_H:0:8}: in its place ?/? at ${P3_F:0:8}, 2 landings since"
expect_eq "ONE-12 precondition: the head is two first-parent commits past F, each prose by the judge's walk" "2|cover prose|cover prose" "$(fixture_git "$P3" rev-list --first-parent --count "$P3_F..$P3_H")|$(pah_cover "$PAH_LIB")"
expect_eq "ONE-13 (AC-1.1) two docs-only commits past a green whole run: the run at F stands in its place, the landings since counted" "$P3_WANT" "$(pah_whole)"
( in_fixture "$P3" || exit 1; bound_marker "$P3" pah-past-card "$P3_PLAN" )
pah_poke "$P3" pah-past-card release-approval --preview "$P3_PLAN"; P3_CARD="$PAH_OUT"
pah_poke "$P3" pah-past-card landing-report --scorecard "$P3_PLAN"; P3_SCORE="$PAH_OUT"
run_close_as pah-past-close "$P3" run
expect_eq "ONE-14 …close-out delivers at that head (exit 0)" "0" "$CO_RC"
[ "$CO_RC" = 0 ] || printf '      close-out said: %s\n' "$(printf '%s\n' "$CO_OUT" | tail -3)"
expect_eq "ONE-15 …and the card, the scorecard and the continuation print that one state" "one: $P3_WANT" \
  "$(pah_one "$(pah_card_state "$P3_CARD")" "$(pah_score_state "$P3_SCORE")" "$(pah_cont_state "$P3/$CONT_REL")")"
expect_eq "ONE-16 …the card marks it green" "✅" "$(pah_card_mark "$P3_CARD")"
pah_rel() { printf '%s\n' "$1" | tr '\n' ' ' | tr -s ' ' | /usr/bin/grep -oE '[0-9]+\. Release'; }
expect_eq "ONE-16b …and asks no release approval to settle it, on the card whose whole-suite line was read above" "" "$(pah_rel "$P3_CARD")"
# The split arm: a copy of close-out.sh whose continuation prints green for the run, at a head it delivers at.
pah_world one-split "" 0
P2="$PAH_P"; P2_F="$PAH_F"; pah_past README.md docs/notes.md
PAH_MUT="$SANDBOX/mut-scripts"
cp -R "$REPO_ROOT/payload/scripts" "$PAH_MUT"
sed 's/whole_text="$(proof_whole_text "$PLAN" "$ROOT")"/whole_text="green at $(proof_last "$PLAN" regression | cut -c1-8)"/' "$REPO_ROOT/payload/scripts/close-out.sh" \
  > "$PAH_MUT/close-out.sh"
expect_eq "ONE-8 precondition: the copy differs from close-out.sh at the printer's call alone" "1" \
  "$(diff "$REPO_ROOT/payload/scripts/close-out.sh" "$PAH_MUT/close-out.sh" | /usr/bin/grep -c '^>')"
PAH_SCRIPT_KEEP="$SCRIPT"; SCRIPT="$PAH_MUT/close-out.sh"
run_close_as pah-split-close "$P2" run
SCRIPT="$PAH_SCRIPT_KEEP"
expect_eq "ONE-9 the copy ran: close-out delivers (exit 0) and its continuation's line reads green at the whole run's head" \
  "0|green at ${P2_F:0:8}" "$CO_RC|$(pah_cont_state "$P2/$CONT_REL")"
expect_regex "ONE-10 …and the check over the card, the scorecard and that continuation reads split" '^split: ' \
  "$(pah_one "$(pah_card_state "$P3_CARD")" "$(pah_score_state "$P3_SCORE")" "$(pah_cont_state "$P2/$CONT_REL")")"
section "§PROSE-PAST: a commit of the release's own documents past a proven version leaves it proven with no check, and one of code does not (AC-4.3)"
# fails-when: a release-document commit past F asks another whole run, or a code commit past F reads proven.
pah_unproven() { pah_fn "$PAH_LIB" proof_unproven "$PAH_PLAN" "$PAH_P" "$PAH_H"; echo "rc=$?"; }  # -> the refusal's words, then rc=
pah_world past-release "" 0
P4_F="$PAH_F"; pah_past CHANGELOG.md,payload/.claude-plugin/plugin.json
expect_eq "ONE-17 (AC-4.3) one commit of release documents past F, no check recorded at it: the run at F stands in its place, no landing owes a run" "no whole run at ${PAH_H:0:8}: in its place ?/? at ${P4_F:0:8}, 1 landing since" "$(pah_whole)"
expect_eq "ONE-17a …and the version is proven: proof_unproven refuses nothing" "rc=1" "$(pah_unproven)"
# fails-when: a commit that moved code past F is read as prose, so the head reads green with no pass at it.
pah_world past-code "" 0
P5="$PAH_P"; P5_F="$PAH_F"; pah_past payload/scripts/x.sh
P5_C="$PAH_H"
expect_eq "ONE-19 (AC-1.3) one code commit past F: not covered, that landing named" "1 of 1 landing not covered since green at ${P5_F:0:8}: ${P5_C:0:8}" "$(pah_whole)"
( in_fixture "$P5" || exit 1; bound_marker "$P5" pah-code-card "$PAH_PLAN" )
pah_poke "$P5" pah-code-card release-approval --preview "$PAH_PLAN"
expect_regex "ONE-19a …and its card asks no release approval, saying the version is not proven and where the follower stands" "Release is not asked: the version [0-9a-f]{8} is not proven: .*the follower not started" "$(printf '%s\n' "$PAH_OUT" | tr '\n' ' ' | tr -s ' ')"
expect_regex "ONE-19a2 …and proof_unproven refuses it, naming the follower and the next step (exit 0)" "^the version [0-9a-f]{8} is not proven: .*the follower not started; the next tick starts it.* rc=0 $" "$(pah_unproven | tr '\n' ' ')"
pah_past README.md
expect_eq "ONE-19b …and a docs commit after it leaves the code commit alone not covered, the two landings counted" "1 of 2 landings not covered since green at ${P5_F:0:8}: ${P5_C:0:8}" "$(pah_whole)"
# fails-when: the judge's cover at F is not asked, so a red whole run with one docs commit past it reads green.
pah_world past-red "$PAH_OWED" 0; P6_F="$PAH_F"; pah_past README.md
expect_eq "ONE-19c (REQ-1) a red whole run at F and one docs-only commit past it: each red named not since, the landing counted" "no whole run at ${PAH_H:0:8}: in its place ?/? at ${P6_F:0:8}, 1 landing since; red there: notify.test.sh not since; rehearsal-failed-review.test.sh not since; shell-lint.test.sh not since; sitrep.test.sh not since" "$(pah_whole)"
# THE MUTANT: the gate's walk reads every commit past F as code. fails-when: the printer greens past F on any other basis.
PAH_MUTLIB="$SANDBOX/mut-lib"; cp -R "$PAH_LIB" "$PAH_MUTLIB"
cat >> "$PAH_MUTLIB/proof.sh" <<'PAH_MUT'
_proof_path_walk() { local c; _PROOF_WALK=""; for c in $(git -C "$1" rev-list --first-parent --reverse "$2..$3"); do _PROOF_WALK="$_PROOF_WALK"$'\n'"C"$'\t'"$c"$'\t0\t0'; done; }
PAH_MUT
PAH_P="$P3"; PAH_PLAN="$P3_PLAN"
pah_walk() { pah_fn "$1" _proof_past_f "$P3_PLAN" "$P3" "$P3_F" "$P3_H" list | awk '{ printf "%s%s", (NR > 1 ? "|" : ""), $NF }'; }  # <lib> -> each commit's state F..H
P3_L="$(fixture_git "$P3" rev-list --first-parent --reverse "$P3_F..$P3_H" | head -1)"
expect_eq "ONE-20 precondition: the walk reads each docs commit prose, and the mutant runs, its walk reading each as code" "prose|prose~code|code" "$(pah_walk "$PAH_LIB")~$(pah_walk "$PAH_MUTLIB")"
expect_eq "ONE-21 …and under it the docs head reads not covered, so the walk's basis is what turned it green" "2 of 2 landings not covered since green at ${P3_F:0:8}: ${P3_L:0:8} and 1 more" "$(pah_whole "$PAH_MUTLIB")"

section "§GREEN-AT: a whole run that passed is never drawn red: past it, green at its commit with the landings since"
# fails-when: a proof not at the head is drawn red, so a green whole run with one landing past it prints red; a landing's
# own green verdict covers it, where only a whole run at or past it does; or the rule takes the newest proof rather than
# the newest in the head's first-parent history.
ga_stands() { pah_fn "$PAH_LIB" proof_stands "$PAH_PLAN" "$PAH_P"; }
pah_world green-at "" 1
printf 'run/v1|ev=verdict|row=T3|commit=%s|suite=a.test.sh|result=green|log=/rec/T3-a.log|at=2026-10-04T15:00:00Z\n' "$PAH_H" >> "$(co_log "$PAH_P")"
seal_fixture "$PAH_PLAN" "$PAH_P/$LOG_REL"
GA_P="$PAH_P"; GA_PLAN="$PAH_PLAN"; GA_F="$PAH_F"; GA_H="$PAH_H"
expect_eq "GA-0 precondition: one first-parent landing past the green whole run, its own suite green at it, and the reader reads it code, the head unproved" \
  "1|landing $GA_H row=T3 suites=a.test.sh code|state unproved commit ${GA_H:0:12} (row T3) is not proved: it changes code past the last whole run" \
  "$(fixture_git "$GA_P" rev-list --first-parent --count "$GA_F..$GA_H")|$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$GA_PLAN" head-proof 2>/dev/null | sed -n '2,3p' | paste -sd'|' -)"
expect_eq "GA-1 (AC-8.3) the rule: the whole run at F, one landing since, that landing not covered though its suite is green at it" \
  "$(printf 'uncovered\t%s\t1\t%s' "$GA_F" "$GA_H")" "$(ga_stands)"
GA_WHOLE="$(pah_whole)"
GA_WANT="1 of 1 landing not covered since green at ${GA_F:0:8}: ${GA_H:0:8}"
expect_eq "GA-2 (AC-8.3) the whole-run text: green at the run's commit, the landing since named not covered" "$GA_WANT" "$GA_WHOLE"
( in_fixture "$GA_P" || exit 1; bound_marker "$GA_P" pah-green-at "$GA_PLAN" )
pah_poke "$GA_P" pah-green-at landing-report --scorecard "$GA_PLAN"; GA_SCORE="$PAH_OUT"; GA_SCORE_RC="$PAH_RC"
pah_poke "$GA_P" pah-green-at release-approval --preview "$GA_PLAN"; GA_CARD="$PAH_OUT"
expect_eq "GA-4 (AC-8.3) the scorecard prints it (exit 0), and the card marks it not covered" \
  "0|$GA_WANT|✖️ whole suite: $GA_WANT" "$GA_SCORE_RC|$(pah_score_state "$GA_SCORE")|$(pah_card_mark "$GA_CARD") whole suite: $(pah_card_state "$GA_CARD")"
# The newest proof is off the head's history: a whole run at a commit made from F that no branch holds.
GA_SIDE="$(fixture_git "$GA_P" commit-tree "$GA_F^{tree}" -p "$GA_F" -m 'side: off the working branch')"
bash -c '. "$1/run.sh" && . "$1/proof.sh" && LOG_AT=2026-10-04T16:00:00Z proof_event "$2" kind=regression "head=$3" "evidence=record/wave-01-fixture/regression-run-$3.log"' \
  _ "$PAH_LIB" "$GA_PLAN" "$GA_SIDE"
expect_eq "GA-5 precondition: the newest regression proof is that commit, which is no ancestor of the head" "$GA_SIDE|1" \
  "$(pah_fn "$PAH_LIB" proof_last "$GA_PLAN" regression)|$(fixture_git "$GA_P" merge-base --is-ancestor "$GA_SIDE" "$GA_H"; echo $?)"
expect_eq "GA-6 …the rule still names the run at F, the newest in the head's first-parent history, and the text is unchanged" \
  "$(printf 'uncovered\t%s\t1\t%s' "$GA_F" "$GA_H")|$GA_WANT" "$(ga_stands)|$(pah_whole)"
# fails-when: a reader judges proven apart from proof_stands, so a newer whole run off the head's history turns the head's
# state unproved while the card and a task read it proven; or a judge that prints nothing lets the release through.
pah_world green-at-off "" 0; GO_F="$PAH_F"
GO_SIDE="$(fixture_git "$PAH_P" commit-tree "$GO_F^{tree}" -p "$GO_F" -m 'side: off the working branch')"
bash -c '. "$1/run.sh" && . "$1/proof.sh" && LOG_AT=2026-10-04T16:00:00Z proof_event "$2" kind=regression "head=$3" "evidence=record/wave-01-fixture/regression-run-$3.log"' \
  _ "$PAH_LIB" "$PAH_PLAN" "$GO_SIDE"
( in_fixture "$PAH_P" || exit 1; bound_marker "$PAH_P" pah-green-off "$PAH_PLAN" )
pah_poke "$PAH_P" pah-green-off release-approval --preview "$PAH_PLAN"
GO_TASK="$(bash -c '. "$1/loader.sh" && bionic_need units.sh units_proven && units_proven "$2" "$3"; echo "$? $UNITS_PROVEN_ST"' _ "$PAH_LIB" "$PAH_PLAN" "$PAH_P" 2>/dev/null)"
expect_eq "GA-8 a green whole run at the head and a newer one off its history: the head's state, the card and a task's state read one judge, proven" \
  "$GO_F|state proved|✅|0|0 covered" \
  "$(fixture_git "$PAH_P" rev-parse wave/01-fixture)|$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$PAH_PLAN" head-proof 2>/dev/null | /usr/bin/grep '^state ')|$(pah_card_mark "$PAH_OUT")|$(printf '%s\n' "$PAH_OUT" | /usr/bin/grep -c 'Release is not asked')|$GO_TASK"
GO_MUT="$SANDBOX/mut-judge"; cp -R "$PAH_LIB" "$GO_MUT"
printf '%s\n' '_proof_derive() { :; }' >> "$GO_MUT/proof.sh"
go_stands() { pah_fn "$1" proof_stands "$PAH_PLAN" "$PAH_P" | cut -f1; }  # <lib> -> its judge's state
expect_eq "GA-9 precondition: the judge reads the head covered, and in a copy whose derived answers print nothing it prints nothing" "covered|" "$(go_stands "$PAH_LIB")|$(go_stands "$GO_MUT")"
expect_regex "GA-10 …and under that copy the release is refused, the version named not proven (exit 0)" "^the version ${GO_F:0:8} is not proven: .* rc=0 $" \
  "$({ pah_fn "$GO_MUT" proof_unproven "$PAH_PLAN" "$PAH_P" "$GO_F"; echo "rc=$?"; } | tr '\n' ' ')"

section "§LOG: the proof readers answer from the reader's facts, so a proof the run's log alone holds stands"
# fails-when: facts_state, proof_last or proof_approved_head read the plan's text themselves, so a review
# reading, a regression proof or an approval written only as a run/v1 event reads absent; or a fact read once is
# served after the plan changed under the same process.
PL="$(co_fixture log)"; advance_to "$PL" 8
PL_PLAN="$PL/$PLAN_REL"; PL_H="$(fixture_git "$PL" rev-parse wave/01-fixture)"; PL_REC="$PL/.bionic/docs/record/wave-01-fixture"; PL_LOG="$(run_log "$PL_PLAN")"
for q in evidence adversarial structure; do
  printf '# %s\n\nNo findings.\n' "$q" > "$PL_REC/critic-$q.md"
  printf 'run/v1|ev=proof|kind=review|head=%s|evidence=record/wave-01-fixture/critic-%s.md|question=%s|reader=w-critic|result=pass|scope=piece|at=2026-10-04T12:00:00Z\n' \
    "$PL_H" "$q" "$q" >> "$PL_LOG"
done
seal_fixture "$PL_PLAN" "$PL_LOG"
pl_state() { pah_fn "$PAH_LIB" facts_state "$PL_PLAN" "$PL_H" | awk -F'\t' '$1 == "review" && $4 == "piece" { printf "%s%s=%s", (n++ ? " " : ""), $2, $5 }'; }
expect_eq "LOG-1 precondition: the three readings in the run's log are each covered at the head" \
  "evidence=covered adversarial=covered structure=covered" "$(pl_state)"
printf 'run/v1|ev=proof|kind=regression|head=%s|evidence=record/wave-01-fixture/regression-run.log|at=2026-10-04T12:30:00Z\n' "$PL_H" >> "$PL_LOG"
printf 'run/v1|ev=approval|key=copy:c1|by=fixture|head=%s|said=merge it|at=2026-10-04T12:40:00Z\n' "$PL_H" >> "$PL_LOG"
seal_fixture "$PL_PLAN" "$PL_LOG"
expect_eq "LOG-2 precondition: the plan holds no adversarial reading and the log holds it as an event" "0|yes" \
  "$(/usr/bin/grep -c 'question=adversarial' "$PL_PLAN")|$(awk 'index($0, "|ev=proof|") && index($0, "|question=adversarial|") { f = 1 } END { print (f ? "yes" : "no") }' "$PL_LOG")"
expect_eq "LOG-3 a review reading the log alone holds is covered, as the other two are" \
  "evidence=covered adversarial=covered structure=covered" "$(pl_state)"
expect_eq "LOG-4 …the regression proof and an approval the log alone holds are read at their head" "$PL_H|$PL_H" \
  "$(bash -c '. "$1/proof.sh" && printf "%s|%s" "$(proof_last "$2" regression)" "$(proof_approved_head "$2" copy:c1)"' _ "$PAH_LIB" "$PL_PLAN")"
# fails-when: the facts are kept for the process past a change, so a proof written between two reads is not seen.
expect_eq "LOG-5 a proof written between two reads in one process is read by the second" "$PL_H|0000000000000000000000000000000000000001" \
  "$(bash -c '. "$1/proof.sh" || exit 1; a="$(proof_last "$2" task)"; a="$(proof_last "$2" regression)"
    printf "run/v1|ev=proof|kind=regression|head=%s|evidence=x|at=2026-10-04T13:00:00Z\n" 0000000000000000000000000000000000000001 >> "$3"
    . "$4"; seal_fixture "$2" "$3"
    printf "%s|%s" "$a" "$(proof_last "$2" regression)"' _ "$PAH_LIB" "$PL_PLAN" "$PL_LOG" "$REPO_ROOT/tests/lib/seal-fixture.sh")"

# fails-when: a suite proof-add inherited writes to the log is owed again; or two suites inherited at one head read as one.
for s in b c; do printf 'run/v1|ev=proof|kind=inherited|head=%s|evidence=record/wave-01-fixture/i-%s.log|suite=%s.test.sh|base=%s|at=2026-10-04T13:2%s:00Z\n' "$PL_H" "$s" "$s" "$PL_H" "${#s}" >> "$PL_LOG"; done
seal_fixture "$PL_PLAN" "$PL_LOG"
expect_eq "LOG-6 two suites the log inherits at one head are two debts, each read once" \
  "b.test.sh,c.test.sh|2" \
  "$(bash -c '. "$1/proof.sh" && printf "%s|%s" "$(proof_inherited "$2")" "$(proof_inherited_lines "$2" | grep -c "^inherited: ")"' _ "$PAH_LIB" "$PL_PLAN")"
# fails-when: the base is read from a base-sha: line in the page's body, and not from the header.
PL_B="$(sed -n 's/^base-sha: //p' "$PL_PLAN")"; printf '\n## Notes\n\n  base-sha: %s\n' "$PL_H" >> "$PL_PLAN"
expect_eq "LOG-7 the base is the header's, a commit other than the one a line of the body names" "$PL_B|$PL_H|yes" \
  "$(bash -c '. "$1/proof.sh" && proof_plan_base "$2" "$3"' _ "$PAH_LIB" "$PL_PLAN" "$PL")|$(sed -n 's/^  base-sha: //p' "$PL_PLAN")|$([ -n "$PL_B" ] && [ "$PL_B" != "$PL_H" ] && echo yes)"
# fails-when: a judge of the findings reads their moves elsewhere than the review proof the state keeps.
R=record/wave-01-fixture/mv.md; printf 'reviewed: a..b\nfindings: 1\nfinding: 1 S3 on c.sh:1 t\nsentence: 1 s\n' > "$PL/.bionic/docs/$R"
for e in "proof|kind=review|head=$PL_H|evidence=$R|question=mv|result=pass" "finding|ref=$R#1|to=fix|by=o|words=w|why=y" "finding|ref=$R#2|to=fixed|row=T7|by=o" \
  "finding|ref=$R#3|to=fixed|row=T1|by=o"; do echo "run/v1|ev=$e|at=2026-10-04T14:00:00Z" >> "$PL_LOG"; done; seal_fixture "$PL_PLAN" "$PL_LOG"
expect_eq "LOG-8 each judge reads a review's moves from the log alone" "T1 #3|T7 #2|fail|#2 fixed T7" "$(bash -c '. "$1/proof.sh" && . "$1/line.sh" && {
  _proof_moved_fixed "$2" | sort; proof_readings_derived "$2" "$3" | grep "$4" | sed "s/.*|result=//; s/|.*//"; _line_moves "$2" T7 | grep T7; } | sed "s#$4##; s#\t# #g; s#^ ##" | paste -sd"|" -' _ "$PAH_LIB" "$PL_PLAN" "$PL" "$R")"
# fails-when: the inherited debts, the findings, the review proofs or a record's state are read elsewhere than the log.
LG9='. "$1/proof.sh" && _proof_reader_load || exit 9
  _proof_findings_load "$2" && _proof_reviews_load "$2" && printf "%s|%s|%s|%s" "$(proof_inherited "$2")" "$(printf "%s\n" "$_PROOF_FINDINGS" | grep -c "^finding|")" "$(printf "%s\n" "$_PROOF_REVIEWS" | cut -f1 | sort | uniq -c | tr -s " " | paste -sd, -)" \
    "$(_proof_read "$3" "\$1 == \"inherited\" { n++ } END { print n + 0 }")"'
expect_eq "LOG-9 the inherited debts, the findings, the review proofs and a record's state are asked of the log" \
  "b.test.sh,c.test.sh|3| 3 M, 3 P, 6 R|2" "$(bash -c "$LG9" _ "$PAH_LIB" "$PL_PLAN" "$PL_REC/run.log")"

section "§KEEP: nothing is kept beside the copy, and every caller is served from the log"
# fails-when: an approval planted in a leftover state, at the old path or beside the copy, is read by a process that decides
# nothing or by a deciding one; or an ask keeps a file beside the copy; or a failed fold is taken as the run's facts; or a
# fold that failed reaches the judge
pks() { printf '%s/bionic-seal' "$(git -C "$1" rev-parse --path-format=absolute --git-common-dir)"; }  # <project> -> its seal home, beside the copy
PK="$SANDBOX/keep"; PK_S="$(pks "$PL")"; mkdir -p "$PK"
pk() { TMPDIR="$PK" bash -c '. "$1/proof.sh" && _PROOF_FRESH="$3" _proof_approved_head "$2" release' _ "$PAH_LIB" "$PL_PLAN" "${1:-}"; }  # [<fresh>] -> a fresh process's `release` approval head
PK_STEM="$(_seal_copy "$PL_PLAN")"; PK_STEM="${PK_STEM%.log}"
pkf() { ls -d "$PK_STEM".* 2>/dev/null | grep -v -E '[.](log|keys|copy)$'; }  # -> each file beside the copy but its log, keys and record
PK_O="$PL/.bionic/tmp/present/${PL_REC##*/}.state"; mkdir -p "${PK_O%/*}"; PK_I="run/v1|ev=approval|key=release|by=intruder|head=$PL_H|said=x|at=2026-10-04T14:00:00Z"
printf 'present/v3|0|1\n%s\n' "$PK_I" > "$PK_O"; PK_1="$(grep -c intruder "$PK_O")|$(pk)|$(pk 1)"; PK_F="$(seal_leftover "$PL_PLAN" .present "present/v3|0|1" "$PK_I")"
expect_eq "KEEP-1 an approval planted in a leftover state, at the old path or beside the copy, is read by no process, deciding or not" \
  "1|||1|||1" "$PK_1|$(grep -c intruder "$PK_F")|$(pk)|$(pk 1)|$(pkf | wc -l | tr -d ' ')"; rm -f "$PK_F" "$PK_O"
for i in 1 2 3; do pk >/dev/null; RUN_LOG="$PL_LOG" bash -c '. "$1/log.sh" && log_append hand what=note "why=$2"' _ "$PAH_LIB" "k$i"; done; pk >/dev/null
expect_eq "KEEP-3 asks over a growing log keep no file beside the copy, where the copy stands" "0|1" "$(pkf | wc -l | tr -d ' ')|$(ls "$PK_S" | grep -c '\.log$')"
pf() { rm -rf "$PK/f"; mkdir -p "$PK/f"; TMPDIR="$PK/f" PK_STEM="$PK_STEM" bash -c '. "$1/proof.sh" && _proof_reader_load || exit 1; fn="$5" pp="$3" px="$4"; eval "$(declare -f $fn | sed 1s/$fn/pf_real/)"; eval "$fn() { printf \"\$pp\"; return \$px; }"; _proof_facts "$2" > "$TMPDIR/o" 2> "$TMPDIR/e"; rc=$?; eval "$fn() { pf_real \"\$@\"; }"
  printf "%s|%s|%s|%s|%s|%s" $rc "$(wc -l < "$TMPDIR/o")" "${_PROOF_FACTS_KEY:+key}" "$(ls -d "$PK_STEM".* 2>/dev/null | grep -v -c -E "[.](log|keys|copy)$")" "$(grep -cF "$2" "$TMPDIR/e")" "$(proof_last "$2" regression)" | tr -d " "' _ "$PAH_LIB" "${PF_PLAN:-$PL_PLAN}" "$2" "$3" "$1"; }  # <reader stood in> <what it prints> <its exit> -> exit|lines served|key|files kept|stderr lines naming the plan|newest regression head
PL_R=0000000000000000000000000000000000000001; expect_eq "KEEP-4 a fold that fails, or with a stage of its pipeline killed, is an error naming the plan, is kept nowhere, and the next ask folds the whole" "2|0||0|1|$PL_R~2|0||0|1|$PL_R" "$(pf reader_fill '' 2)~$(pf reader_lines 'run/v1|ev=x\n' 128)"
expect_eq "KEEP-5 an empty read that succeeds is a run with no fact, under a key, kept nowhere" "0|0|key|0|0|$PL_R" "$(pf reader_lines '' 0)"
pg() { rm -rf "$PK/g"; mkdir -p "$PK/g"; TMPDIR="$PK/g" bash -c '. "$1/roots.sh" && . "$1/proof.sh" && _proof_reader_load || exit 1; [ "$4" = whole ] || { reader_facts() { return 1; }; reader_fill() { return 1; }; }; p="$2" h="$3"; eval "$5"' _ "$PAH_LIB" "$PL_PLAN" "$PL_H" "$@" 2>/dev/null; }  # <whole|failing> <script over $p and $h> -> its output in a fresh process and TMPDIR
PG_J='o="$(facts_state "$p" "$h")"; printf "%s|%s" $? "$(printf "%s" "$o" | grep -c "^review")"'; expect_eq "KEEP-7 with the reader failing the judge exits 2 and prints no chain, where whole it prints every chain" "2|0~0|5" "$(pg failing "$PG_J")~$(pg whole "$PG_J")"
PG_5='{ proof_approved_head "$p" copy:c1; a=$?; _proof_floor_match "$p" "$p" "" "$h" 0; b=$?; proof_chain_head "$p" structure; c=$?; proof_last "$p" regression; d=$?; _facts_check_at "$p" "$h" "$h"; } >/dev/null; printf "%s|%s|%s|%s|%s" $a $b $c $d $?'; expect_eq "KEEP-8 …and each of the other five readers of the fold hands the failure back, exit 2, where whole it answers" "2|2|2|2|2~0|1|0|0|0" "$(pg failing "$PG_5")~$(pg whole "$PG_5")"
expect_eq "KEEP-9 a lookup of the run log that dies is a failed fold, never a run with no log" "2|0||0|1|$PL_R" "$(pf reader_record '' 128)"

section "§FOLD: a caller of the fold hears it fail: what writes from the facts writes nothing and exits 2, what shows them says they could not be read"
# fails-when: a reader question asked in-process, close-out's continuation, the release card, a waiver, the bound line,
# the tick's words, the hand-holds count or a checked ask reads a fold that failed as a run with no fact.
# The stand-in copies hooks/ and payload/scripts/, its reader_facts, the log's fill and the kept fold exiting 128 inside any
# function PAH_IN names.
PF_ST="$SANDBOX/stand"; mkdir -p "$PF_ST/payload"; cp -R "$BIONIC_HOOKS_DIR" "$PF_ST/hooks"; cp -R "$REPO_ROOT/payload/scripts" "$PF_ST/payload/scripts"; ln -s ../hooks "$PF_ST/payload/hooks"
printf '%s\n' 'eval "pf_whole_$(declare -f reader_facts)"; reader_facts() { case " ${FUNCNAME[*]} " in *" ${PAH_IN:-} "*) return 128 ;; esac; pf_whole_reader_facts "$@"; }' >> "$PF_ST/payload/scripts/lib/reader.sh"
printf '%s\n' 'eval "pf_whole_$(declare -f reader_fill)"; reader_fill() { case " ${FUNCNAME[*]} reader_facts " in *" ${PAH_IN:-} "*) return 128 ;; esac; pf_whole_reader_fill "$@"; }' >> "$PF_ST/payload/scripts/lib/reader.sh"
printf '%s\n' 'eval "pf_whole$(declare -f _reader_kept_fold)"; _reader_kept_fold() { case " ${FUNCNAME[*]} reader_facts " in *" ${PAH_IN:-} "*) return 128 ;; esac; pf_whole_reader_kept_fold "$@"; }' >> "$PF_ST/payload/scripts/lib/reader.sh"
pfu() { printf '%s|%s' "$1" "$(printf '%s\n' "$2" | grep -c "$3")|$(printf '%s\n' "$2" | grep -c "could not be read\|could not tell: the run's kept answers did not load")"; }  # <exit> <output> <fact's pattern> -> exit|fact lines|could-not-read lines
PF_RS='. "$1/run.sh"; o="$(run_step "$2")"; printf "%s|%s" $? "$o" | tr "\n" " "'
expect_eq "FOLD-1 a reader question run in-process (run_step) exits 2 over a fold that fails; whole, its step and 0" "2|~0|n=8 state=open" \
  "$(PAH_IN=reader_facts bash -c "$PF_RS" _ "$PF_ST/payload/scripts/lib" "$PL_PLAN")~$(bash -c "$PF_RS" _ "$PF_ST/payload/scripts/lib" "$PL_PLAN")"
pf_tmp() { mkdir -p "$SANDBOX/t-$1"; printf '%s' "$SANDBOX/t-$1"; }  # <label> -> a TMPDIR of its own
pf_close() { local p; p="$(co_fixture "fold-$1")"; advance_to "$p" 8
  SCRIPT="$PF_ST/payload/scripts/close-out.sh" TMPDIR="$(pf_tmp "$1")" PAH_IN="$2" run_close_as "pf-$1" "$p" run; pfu "$CO_RC" "$CO_OUT$(cat "$p/$CONT_REL" 2>/dev/null)" '^## Deferrals$'; }  # <label> <function the fold fails in> -> close-out's exit|continuation Deferrals headings|could-not-read lines
expect_eq "FOLD-2 a fold that fails as close-out runs writes no continuation and refuses, exit 2; whole, the continuation written with its Deferrals" "2|0|1~0|1|0" "$(pf_close c main)~$(pf_close w none)"
pah_world fold "" 0; ( in_fixture "$PAH_P" || exit 1; bound_marker "$PAH_P" pah-fold "$PAH_PLAN" )
PF_POKE() { TMPDIR="$(pf_tmp "p$RANDOM")" PAH_POKER="$PF_ST/hooks/session-poker.sh" PAH_IN="$1" pah_poke "$PAH_P" pah-fold "${@:2}"; pfu "$PAH_RC" "$PAH_OUT" "$PF_PAT"; }  # <function the fold fails in> <verb…> -> exit|PF_PAT lines|could-not-read lines
# The poker folds a bound run once before its verb runs, so a failure planted in the verb's own function is never reached.
PF_PAT='whole suite: '; expect_eq "FOLD-3 the release card over a fold that fails is not drawn, exit 2; whole, drawn" "2|0|1~0|1|0" "$(PF_POKE reader_facts release-approval --preview "$PAH_PLAN")~$(PF_POKE none release-approval --preview "$PAH_PLAN")"
PF_PAT='^hand-holds: total='; expect_eq "FOLD-4 the hand-holds count over a fold that fails says it could not tell, exit 2; whole, its total" "2|0|1~0|1|0" "$(PF_POKE reader_facts landing-report --hand-holds "$PAH_PLAN")~$(PF_POKE none landing-report --hand-holds "$PAH_PLAN")"
PF_PAT='question=structure head='; expect_eq "FOLD-5 a waiver over a fold that fails is refused, nothing written; whole, its event is written to the run's log" "2|0|1~0|1|0" "$(PF_POKE reader_facts waive structure --why 'the fixture')~$(PF_POKE none waive structure --why 'the fixture')"
PF_SS="$(sed -n '/^SS_FACTS_PLAN=/p;/^ss_ask() {/,/^}/p;/^print_bound_line() {/,/^}/p' "$BIONIC_HOOKS_DIR/session-start.sh")"
PF_B='BIONIC_LIB="$1"; DOCS=""; HOOK_ROOT=x; . "$1/loader.sh"; eval "$2"; print_bound_line "bound-open $3"'
PF_PAT='current: 8$'; expect_eq "FOLD-6 the bound line over a fold that fails says the facts could not be read where the step stands; whole, the step" "0|0|1~0|1|0" \
  "$(pfu 0 "$(PAH_IN=reader_facts bash -c "$PF_B" _ "$PF_ST/payload/scripts/lib" "$PF_SS" "$PL_PLAN")" "$PF_PAT")~$(pfu 0 "$(bash -c "$PF_B" _ "$PF_ST/payload/scripts/lib" "$PF_SS" "$PL_PLAN")" "$PF_PAT")"
PG_U='. "$1/units.sh"; _units_readings_state "$p"'; expect_eq "FOLD-7 the tick's words for the reviews over a fold that fails say it did not fold, not rigor and scale" \
  "the run's facts could not be read: its facts did not fold; ask again~covered" "$(pg failing "$PG_U")~$(pg whole "$PG_U")"
PF_W="$SANDBOX/stamps-world"; mkdir -p "$PF_W"; git -C "$PF_W" init -q .; printf '%s\n' "stamp/v1|head=$PL_H|dirty=0|rc=0|suites=x.test.sh|at=2026-10-04T14:00:00Z|cmd=x" > "$(git -C "$PF_W" rev-parse --absolute-git-dir)/bionic-stamps"
PF_REC='. "$1/roots.sh" && . "$1/proof.sh" && _proof_fields && _proof_reader_load && _reader_kept_fold() { return 2; }; o="$(_proof_records "$2" "$3")"; printf "%s|%s" $? "$(printf "%s\n" "$o" | grep -c "^R.*stamp$")"'
expect_eq "FOLD-8 stamps with a record that is there and cannot load give nothing and 2; with no record, or one that is absent, each stamp's line and 0" "2|0~0|1~0|1~0|1" \
  "$(bash -c "$PF_REC" _ "$PAH_LIB" "$PF_W" "$PL_REC/run.log")~$(bash -c "$PF_REC" _ "$PAH_LIB" "$PF_W" "")~$(bash -c "$PF_REC" _ "$PAH_LIB" "$PF_W" "$PF_W/absent.log")~$(bash -c "$PF_REC" _ "$PAH_LIB" "$PF_W")"

section "§HEAD: one answer proves a head: the last whole run, each landing since with its suites, then the state"
# fails-when: the list stops after the first commit past the whole run, so one landing is printed; the state is read
# apart from the judge, so the head reads other than the whole run's reds owed; or a landing's own verdict, green or
# red, moves what is printed.
pah_world head "a.test.sh,b.test.sh,c.test.sh" 2
PH_L="$(fixture_git "$PAH_P" rev-list --first-parent --reverse "$PAH_F..$PAH_H")"
ph_read() { local o r; o="$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$PAH_PLAN" head-proof "$@" 2>&1)"; r=$?; printf '%s|rc=%s' "$o" "$r"; }
expect_eq "HEAD-0 precondition: two landings past the whole run, the second the working head" "2|${PAH_H}" \
  "$(printf '%s\n' "$PH_L" | /usr/bin/grep -c .)|$(printf '%s\n' "$PH_L" | tail -1)"
PH_1="$(ph_read)"
expect_eq "HEAD-1 the reader prints the whole run, each landing with its row, suites and kind, then the state: the whole run's reds owed, though the landings were green on them (exit 1)" \
  "whole $PAH_F rc=- owed=a.test.sh,b.test.sh,c.test.sh
landing $(printf '%s\n' "$PH_L" | head -1) row=T3 suites=a.test.sh,c.test.sh code
landing $PAH_H row=T4 suites=b.test.sh code
state owed a.test.sh,b.test.sh,c.test.sh|rc=1" "$PH_1"
printf 'run/v1|ev=verdict|row=T4|commit=%s|suite=b.test.sh|result=red|log=/rec/T4-b.log|at=2026-10-04T15:00:00Z\n' "$PAH_H" >> "$(co_log "$PAH_P")"
seal_fixture "$PAH_PLAN" "$PAH_P/$LOG_REL"
expect_eq "HEAD-2 a newer red of the second landing's suite: that landing still reads code, and the head owes the whole run's reds as before (exit 1)" \
  "landing $PAH_H row=T4 suites=b.test.sh code
state owed a.test.sh,b.test.sh,c.test.sh|rc=1" "$(ph_read "$PAH_H" | tail -2)"
# fails-when: the walk past the whole run skips a landing of code, so it reads proved; a landing's own verdict moves its
# state; the word to merge the fixture lays at the head is no proof of it.
pah_world head-own "" 1
PH_3="landing $PAH_H row=T3 suites=a.test.sh code
state unproved commit ${PAH_H:0:12} (row T3) is not proved: it changes code past the last whole run|rc=1"
expect_eq "HEAD-3 a landing of code past the green whole run: code, and the head unproved naming it (exit 1)" "$PH_3" "$(ph_read | tail -2)"
printf 'run/v1|ev=verdict|row=T3|commit=%s|suite=a.test.sh|result=red|log=/rec/T3-a.log|at=2026-10-04T15:00:00Z\n' "$PAH_H" >> "$(co_log "$PAH_P")"
seal_fixture "$PAH_PLAN" "$PAH_P/$LOG_REL"
expect_eq "HEAD-3b …and a red verdict of its suite at it changes nothing printed" "$PH_3" "$(ph_read | tail -2)"

section "§RANGES: a later read is the change since the record's last range, added to the same record; its ranges are its cover (AC-17.1)"
# fails-when: a code commit past a passed review owes more than the change since its last range; a record that gains a
# range is refused or read at its first range; or its findings are its first range's.
pah_world ranges "" 0; RG_F="$PAH_F"; pah_past payload/scripts/x.sh; RG_C="$PAH_H"
RG_REC="record/wave-01-fixture/adversarial-piece.md"; RG_ABS="$PAH_P/.bionic/docs/$RG_REC"
rg_lib() { bash -c '. "$1/roots.sh" && . "$1/proof.sh" && shift && "$@"' _ "$PAH_LIB" "$@" 2>&1; }  # <function> [<arg>...]
rg_fact() { rg_lib facts_state "$PAH_PLAN" "$RG_C" | awk -F'\t' -v q="$1" '$1 == "review" && $2 == q && $4 == "piece" { print $5, $6 }'; }  # <question> -> its piece line's state
rg_add() { printf '\nreviewed: %s..%s\nquestion: adversarial\nresult: pass\nscope: piece\nfindings: 1\nfinding: 2 S3 on payload/scripts/x.sh:1 %s\n' "$1" "$RG_C" "$2" >> "$RG_ABS"; }  # <from> <title> -> a range appended
expect_eq "RG-1 a code commit past the passed review: the question owes the change since the record's range, and no more" \
  "uncovered $RG_F..$RG_C" "$(rg_fact adversarial)"
cp "$RG_ABS" "$RG_ABS.one"; rg_add "${RG_F:0:10}" 'the x writer drops its error'
expect_eq "RG-2 the record with that range appended reads as one record (exit 0): its newest range's result and start" \
  "pass piece ${RG_F:0:10}|0" "$(rg_lib proof_reading "$RG_ABS" adversarial; printf '|%s' $?)"
expect_eq "RG-3 …its head is the newest range's end, and its findings are the newest range's" \
  "$RG_C~2 S3 on payload/scripts/x.sh:1 0 the x writer drops its error" \
  "$(rg_lib proof_attested review "$RG_ABS" "$PAH_P" "$PAH_PLAN" adversarial "$PAH_P" "$RG_C")~$(rg_lib proof_findings "$RG_ABS" | cut -f1-6 | tr '\t' ' ')"
printf 'run/v1|ev=proof|kind=review|head=%s|evidence=%s|question=adversarial|reader=w-read|result=pass|scope=piece|at=2026-10-04T14:00:00Z\n' "$RG_C" "$RG_REC" >> "$(co_log "$PAH_P")"
seal_fixture "$PAH_PLAN" "$PAH_P/$LOG_REL"
expect_eq "RG-4 registered at its end, the record covers the question, and a question read only to F still owes F..C" \
  "covered ~uncovered $RG_F..$RG_C" "$(rg_fact adversarial)~$(rg_fact structure)"
cp "$RG_ABS.one" "$RG_ABS"; rg_add "$(fixture_git "$PAH_P" rev-list --max-parents=0 HEAD | head -1)" 'a range that skips'
expect_eq "RG-5 a range that does not start where the record's last one ended is refused (exit 1), naming that end" \
  "1|yes" "$(o="$(rg_lib proof_reading "$RG_ABS" adversarial)"; printf '%s|' $?; case "$o" in (*"ended at $RG_F"*|*"ended at ${RG_F:0:10}"*) echo yes ;; (*) echo "$o" ;; esac)"

section "§ONE-RESULT: the judge, the diagnosis, the passes, the waiver, the wall and the brief take one result of a reading, never the word its reviewer wrote"
# fails-when: one of them reads the written word, so a reading written fail whose findings all ship is failed to it, or one
# written flag whose finding was called to fix is not; a reading whose fixes all landed is no failed one before a
# diagnosis; or a reading its record has since been added to is read at the newer range.
OR="$SANDBOX/one-result"; ORP="$OR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; ORR=record/wave-01-fixture; ORD="$OR/.bionic/docs/$ORR"
mkdir -p "${ORP%/*}" "$ORD/briefs"; git -C "$OR" init -q -b wave/01-fixture
or_c() { printf 'x\n' > "$OR/$1"; fixture_git "$OR" add "$1" && fixture_git "$OR" commit -qm "$1"; fixture_git "$OR" rev-parse HEAD; }  # <file> -> its commit
OR_B="$(or_c b)"; OR_C="$(or_c x.sh)"; OR_D="$(or_c y.sh)"; OR_F="$(or_c f1.sh)"; fr_page "$OR_B" F1 f1.sh > "$ORP"
( in_fixture "$OR" && bound_marker "$OR" pah-or "$ORP" )
or_r() { fr_record "$2" "$3" adversarial "$4" piece "$5" >> "$ORD/$1.md"; fr_proof "$3" "$ORR/$1.md" adversarial "$4" piece "2026-11-02T00:$6:00Z"; }  # <record> <from> <to> <result> <findings> <minute> -> a reading
or_m() { printf 'run/v1|ev=finding|ref=%s#1|to=%s|by=o|words=w|why=y|at=2026-11-02T00:%s:30Z\n' "$ORR/$1.md" "$2" "$3"; }  # <record> <to> <minute> -> its finding's move
or_log() { { fr_open "$OR_C" 4 5 6; cat; } > "$(run_log "$ORP")"; seal_fixture "$ORP"; }
or_read() {  # <head> -> the judge's state~the failed reading a diagnosis is owed after~the passes' exit with none left~the waived records~the wall's gap
  bash -c '. "$1/roots.sh"; . "$1/proof.sh"; . "$1/units.sh"; eval "$4"; UNITS_LOOP_PASSES=0 PLAN="$2" BIONIC_ROOT="$5"
    facts_state "$2" "$3" | awk -F"\t" "\$2 == \"adversarial\" && \$4 == \"piece\" { printf \"%s %s\", \$5, \$7 }"
    units_loop_stop "$2" adversarial; printf "~%s~%s~%s~%s" "$UNITS_DIAG_BEFORE" "$?" "$(proof_waived "$2" | cut -f2)" "$(_eg_reading_gaps double | grep adversarial | cut -f1)"' \
    _ "$PAH_LIB" "$ORP" "$1" "$(sed -n '/^_eg_reading_gaps() {/,/^}/p' "$PAH_LIB/walls.sh")" "$OR" 2>&1; }
{ or_r a1 "$OR_B" "$OR_C" fail 1 02; or_m a1 defer 02; printf 'run/v1|ev=waiver|question=adversarial|head=%s|by=p|why=y|at=2026-11-02T00:03:00Z\n' "$OR_C"
  or_r a2 "$OR_C" "$OR_D" fail 1 04; or_m a2 defer 04; } | or_log
expect_eq "OR-1 two readings written fail whose findings all ship: covered, no diagnosis owed, no pass asked, the waiver standing, no gap" \
  "covered ~~1~$ORR/a1.md~" "$(or_read "$OR_D")"
expect_eq "OR-1b …and with code landed past the last, the act named is the confirming read" "confirming read of adversarial" \
  "$(bash -c '. "$1/roots.sh"; . "$1/owed.sh"; owed_review_act adversarial "$2" "$3" | cut -f1' _ "$PAH_LIB" "$ORP" "$OR" 2>&1)"
rm -f "$ORD"/a*.md; { or_r a1 "$OR_B" "$OR_C" fail 1 02; or_m a1 defer 02; or_r a3 "$OR_C" "$OR_F" fail 1 06; or_m a3 fix 06; } | or_log
expect_eq "OR-1c …and a reading that fails after one whose findings all ship is the question's first failure: no diagnosis owed" \
  "failing ~~1~~failing" "$(or_read "$OR_F")"
rm -f "$ORD"/a*.md; { or_r a1 "$OR_B" "$OR_C" fail 1 02; or_m a1 defer 02; or_r a3 "$OR_C" "$OR_F" fail 1 06; } | or_log
expect_eq "OR-1d …and one that finds the shipped cause again, as it was, takes the call that ships it" "covered ~~1~~" "$(or_read "$OR_F")"
or_fix() { rm -f "$ORD"/a*.md; or_r a1 "$OR_B" "$OR_C" flag 1 02; or_m a1 fix 02; fr_born F1 "$ORR/a1.md#1" 2026-11-02T00:03:00Z; fr_landed F1 "$OR_F" 05; }
{ or_fix; or_r a2 "$OR_C" "$OR_D" pass 0 04; } | or_log
expect_eq "OR-2 one written flag whose finding was called to fix, its fix landed past the pass after it: failing until read again" "failing unconfirmed~~1~~" "$(or_read "$OR_F")"
pah_poke "$OR" pah-or brief R1 or-R1
expect_eq "OR-3 …and the brief of that read names it, from its own head" "0|Failed reading (adversarial): $ORR/a1.md at $OR_C" \
  "$PAH_RC|$(/usr/bin/grep '^Failed reading' "$ORD/briefs/or-R1.md")"
{ or_fix; or_r a3 "$OR_C" "$OR_F" fail 1 06; } | or_log
expect_eq "OR-4 …and a reading that fails after that fix owes a diagnosis: the fixed one counts as failed" "failing ~$ORR/a1.md at ${OR_C:0:12}~0~~failing" "$(or_read "$OR_F")"
{ or_fix; or_r a1 "$OR_C" "$OR_D" pass 0 04; or_r a3 "$OR_D" "$OR_F" fail 1 06; or_m a3 fix 06; } | or_log
expect_eq "OR-5 …as it does once its record holds a passing range read after it" "failing ~$ORR/a1.md at ${OR_C:0:12}~0~~failing" "$(or_read "$OR_F")"

section "§IFS: the library splits its own lists, whatever separators its caller set"
# fails-when: the fold's key splits its lists of libraries and homes on the caller's IFS, so under a tab it covers the
# plan alone and a fold kept before the run's log gained a proof is served after it.
expect_eq "IFS-1 under a tab as the caller's only separator, the second ask reads the proof the log gained after the first" \
  "0000000000000000000000000000000000000001|0000000000000000000000000000000000000002" \
  "$(bash -c '. "$1/proof.sh" || exit 1; IFS=$'"'"'\t'"'"'; a="$(proof_last "$2" regression)"
    printf "run/v1|ev=proof|kind=regression|head=%s|evidence=x|at=2026-10-04T13:10:00Z\n" 0000000000000000000000000000000000000002 >> "$3"
    . "$4"; seal_fixture "$2" "$3"
    printf "%s|%s" "$a" "$(proof_last "$2" regression)"' _ "$PAH_LIB" "$PL_PLAN" "$PL_LOG" "$REPO_ROOT/tests/lib/seal-fixture.sh")"
# fails-when: a rating, what a call is held to or a run's verdict is split on the caller's IFS, so under a tab the finding reads as uncalled and
# a green run's verdict is refused as cut off.
printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: piece\nfindings: 1\nfinding: 1 S2 off lib/c.sh:1 a title\nsentence: 1 a side path fails\n' \
  "${PL_H:0:10}" "${PL_H:0:10}" > "$PL_REC/ifs-pass.md"
LOG_AT=2026-12-01T00:00:00Z bash -c '. "$1/proof.sh" && proof_event "$2" kind=review "head=$3" evidence=record/wave-01-fixture/ifs-pass.md \
  question=adversarial reader=ifs result=flag scope=piece && proof_finding_event "$2" ref=record/wave-01-fixture/ifs-pass.md#1 to=defer by=orchestrator "of=S2 off - lib/c.sh"' _ "$PAH_LIB" "$PL_PLAN" "$PL_H" && . "$REPO_ROOT/tests/lib/seal-fixture.sh" \
  && seal_fixture "$PL_PLAN" "$PL_LOG"
printf 'head=%s dirty=0\nGating: 3 passed, 0 failed\n' "$PL_H" > "$SANDBOX/ifs-run.log"
ifs_read() { bash -c '. "$1/proof.sh" || exit 1; IFS="$2"; printf "%s|%s" "$(proof_findings_standing "$3" | /usr/bin/grep -F ifs-pass.md#)" "$(proof_attested task "$4" "$5" "" "" "" "$6")"' \
  _ "$PAH_LIB" "$1" "$PL_PLAN" "$SANDBOX/ifs-run.log" "$PL" "$PL_H"; }  # <IFS> -> the finding's rated line|the head the run attests
expect_eq "IFS-2 precondition: under the default separators the standing finding reads at its call and the green run attests the head" \
  "record/wave-01-fixture/ifs-pass.md#1 S2 off defer \"a title\"|$PL_H" "$(ifs_read $' \t\n')"
expect_eq "IFS-3 under a tab as the only separator the rating and the verdict read as they do under the default" "$(ifs_read $' \t\n')" "$(ifs_read $'\t')"

section "§EXISTING-TEST: a criterion whose test is a section in the suite reads met at a proven version, nothing registered for it"
# fails-when: a proof is still asked for, so a criterion naming a section of a file the whole run proved green reads
# pending; or the section is not looked for at the proven version, so one still to be written reads met.
pah_world existing "" 0
ET_W="$PAH_P-wave"; mkdir -p "$ET_W/tests"
printf 'section "§MET: the reader holds"\n' > "$ET_W/tests/x.test.sh"
fixture_git "$ET_W" add tests/x.test.sh && fixture_git "$ET_W" commit -qm "T5: the suite's section"
ET_H="$(fixture_git "$ET_W" rev-parse HEAD)"; ET_REL="record/wave-01-fixture/follow-$ET_H.log"
printf 'head=%s dirty=0\ncommand: tests/run.sh\n\nGating suites:\n  x.test.sh                ✓ PASS\n  y.test.sh                ✓ PASS\n──────────\nGating: 2 passed, 0 failed\nrc=0\n' \
  "$ET_H" > "$PAH_P/.bionic/docs/$ET_REL"
LOG_AT=2026-10-04T15:00:00Z bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_event "$2" kind=regression "head=$3" "evidence=$4" rc=0' \
  _ "$PAH_LIB" "$PAH_PLAN" "$ET_H" "$ET_REL"
awk '{ print } index($0, "| Requirement | Approach | Criterion |") == 1 { h = 1; next }
  h == 1 && /^\|---/ { h = 2
    print "| REQ-9 | the suite | AC-9.1 | hermetic | `tests/run.sh --only x.test.sh` § MET → it holds | it reds |"
    print "| REQ-9 | the suite | AC-9.2 | hermetic | `tests/run.sh --only x.test.sh` new § LATER → it holds | it reds |"
    print "| REQ-9 | the suite | AC-9.3 | hermetic | `tests/run.sh --only z.test.sh` § MET → it holds | it reds |" }' \
  "$PAH_PLAN" > "$PAH_PLAN.n" && mv "$PAH_PLAN.n" "$PAH_PLAN"
seal_fixture "$PAH_PLAN" "$(co_log "$PAH_P")"
et_cells() { ( in_fixture "$PAH_P" || exit 9; pah_fn "$PAH_LIB" _proof_ask "$PAH_PLAN" reader_cells "$PAH_PLAN" ) \
  | awk -F'\037' 'index($1, "AC-9.") == 1 { print $1 "|" $2 "|" $3 "|" $5 }'; }
expect_eq "ET-0 precondition: the plan names the three criteria, and the follower's reading proves the version the section was written at" \
  "3|$ET_H" "$(/usr/bin/grep -c '^| REQ-9 |' "$PAH_PLAN")|$( ( in_fixture "$PAH_P" || exit 9; bash -c '. "$1/follow.sh" && follow_proven "$2" "$3" "$4"' _ "$PAH_LIB" "$PAH_PLAN" "$PAH_P" "$ET_H" ) )"
expect_eq "ET-1 the section that stands in a file the run read green is met, by the whole run's log; one to be written, and one of a file the run never read, wait" \
  "AC-9.1|discharged|proof|$ET_REL
AC-9.2|pending||
AC-9.3|pending||" "$(et_cells)"
expect_eq "ET-2 …and nothing was registered for the met criterion" "0" "$(/usr/bin/grep -c 'ac=AC-9.1' "$(co_log "$PAH_P")")"
# A design that names the wrong section: the right one is given on the record, counts once the evidence review names it,
# and the release's facts list it. fails-when: the reader ignores the correction, or takes it before the review does; a
# review that confirms the criterion and does not name the corrected section confirms it; or a refusal writes a line.
awk '{ print } index($0, "| AC-9.3 |") { p = "| REQ-9 | the suite | AC-9."
    print p "4 | human | `tests/x.test.sh` § MET, shown to them | it reds |"; print p "5 | measure | `tools/speed.sh` → at most 5 programs | it reds |" }' \
  "$PAH_PLAN" > "$PAH_PLAN.n" && mv "$PAH_PLAN.n" "$PAH_PLAN"
ET_LOG="$(co_log "$PAH_P")"; ET_REC=record/wave-01-fixture/ev-et.md
printf 'run/v1|ev=dispatch|row=R9|name=w-et|role=bionic:auditor|questions=evidence|deliverable=.bionic/docs/%s|at=2026-10-04T15:10:00Z\n' "$ET_REC" >> "$ET_LOG"
seal_fixture "$PAH_PLAN" "$ET_LOG"; ( in_fixture "$PAH_P" || exit 1; bound_marker "$PAH_P" pah-et "$PAH_PLAN" )
et_was() { et_cells | /usr/bin/grep '^AC-9\.2|'; }
# et_place <criterion> <test> [<why>] -> its exit, whether the run's log grew, and the refusal
et_place() {
  local n; n="$(/usr/bin/grep -c . "$ET_LOG")"
  pah_poke "$PAH_P" pah-et test-place "$1" "$2" --why "${3:-the design was written before the suite}"
  printf '%s|%s|%s' "$PAH_RC" "$(($(/usr/bin/grep -c . "$ET_LOG") - n))" "$(sed -n 's/^.*REFUSED — //p' <<< "$PAH_OUT")"
}
# et_review <what its row for the second criterion says> -> the evidence review registered: its exit
et_review() {
  { fr_record "$PAH_F" "$ET_H" evidence flag piece; printf '| AC | verdict | why |\n|---|---|---|\n| AC-9.2 | CONFIRMED | %s |\n\nverdict: CONFIRMED — read\n' "$1"; } > "$PAH_P/.bionic/docs/$ET_REC"
  pah_poke "$PAH_P" pah-et proof-add review "$ET_REC" --question evidence --reader w-et; printf '%s' "$PAH_RC"
}
et_facts() { pah_poke "$PAH_P" pah-et release-approval --preview "$PAH_PLAN"; printf '%s\n' "$PAH_OUT" | sed -n 's/^corrected: //p' | sed 's/ · /~/g'; }
expect_eq "ET-3 AC-12.3 a section the suite does not hold at the working head is refused, nothing written" \
  "1|0|tests/x.test.sh holds no section GONE at ${ET_H:0:12}. Nothing is written. Fix: name a section a suite holds at the working head: session-poker.sh test-place <AC-id> '<file> § <TITLE>' --why '<why>'." "$(et_place AC-9.2 'x.test.sh § GONE')"
expect_contains "ET-3b …and words that name no section" "1|0|'x.test.sh' names no test file and section." "$(et_place AC-9.2 x.test.sh)"
expect_contains "ET-3c …and the section the design itself names" "1|0|the approved Test cell of AC-9.2 names tests/x.test.sh § LATER already." "$(et_place AC-9.2 'tests/x.test.sh § LATER')"
for k in "4 a person's check, though its cell names a section" "5 a measurement"; do
  expect_contains "ET-4 AC-12.3 …and ${k#* }" "1|0|the approved Test design row of AC-9.${k%% *} names no suite's section to correct" "$(et_place "AC-9.${k%% *}" 'x.test.sh § MET')"
done
for k in "kind=review question=evidence reader=et result=flag scope=piece" "kind=verdict ac=AC-9.3 verdict=REFUTED"; do
  bash -c '. "$1/proof.sh"; LOG_AT=2026-10-04T15:20:00Z proof_event "$2" "${@:3}"' _ "$PAH_LIB" "$PAH_PLAN" "head=$ET_H" evidence=record/wave-01-fixture/ev-no.md $k; done
expect_contains "ET-5 AC-12.3 …and any test for a criterion a review refuted" "1|0|AC-9.3 stands refuted by record/wave-01-fixture/ev-no.md. Nothing is written." "$(et_place AC-9.3 'x.test.sh § MET')"
expect_eq "ET-6 the criterion whose design names a section the suite lacks is owed; the right section is taken (exit 0), one line" "AC-9.2|pending|||0|1|" "$(et_was)|$(et_place AC-9.2 '`x.test.sh` § MET')"
expect_eq "ET-6b AC-12.3 …which says who corrected it, from what to what, and why" "1" \
  "$(/usr/bin/grep -c '^run/v1|ev=place|ac=AC-9.2|was=tests/x.test.sh § LATER|test=tests/x.test.sh § MET|by=orchestrator|why=the design was written before the suite|at=' "$ET_LOG")"
expect_eq "ET-7 AC-12.3 …and the criterion is still owed, though the whole run read that section green, its correction waiting" \
  "AC-9.2|pending|||state=pending correction=tests/x.test.sh § MET (waiting)" "$(et_was)|$(in_fixture "$PAH_P" && bash "$REPO_ROOT/payload/scripts/reader.sh" "$PAH_PLAN" cell AC-9.2 | paste -sd' ' -)"
expect_eq "ET-7b …and the release's facts list it as waiting" \
  "AC-9.2: tests/x.test.sh § LATER is corrected to tests/x.test.sh § MET~waiting~orchestrator, <date>~the design was written before the suite" "$(et_facts | sed 's/, 20[0-9-]*~/, <date>~/')"
expect_eq "ET-7c …and its page says why the criterion is owed" "1" "$(/usr/bin/grep -c 'AC-9.2.*its corrected test waits for the evidence review to confirm it' "$SANDBOX/pah-poker")"
expect_eq "ET-8 a review that confirms the criterion and names another section of like name leaves it waiting, and says so" "0|AC-9.2|pending|||1" \
  "$(et_review 'tests/x.test.sh § METHOD read')|$(et_was)|$(/usr/bin/grep -c 'AC-9.2: its row does not name the corrected test tests/x.test.sh § MET, so this reading confirms no correction' "$SANDBOX/pah-poker")"
expect_eq "ET-9 AC-12.3 one whose row names the corrected section confirms it: the criterion is met by the whole run's log" \
  "0|AC-9.2|discharged|proof|$ET_REL" "$(et_review 'read `tests/x.test.sh` § MET: it proves the criterion')|$(et_was)"
expect_contains "ET-9a …and the facts say which record confirmed it" "~confirmed by $ET_REC~orchestrator, " "$(et_facts)"
et_place AC-9.2 'x.test.sh § MET' 'said again' >/dev/null
expect_eq "ET-9b AC-12.3 …and the facts list every correction, the one a later one replaced and the one that waits" \
  "AC-9.2: tests/x.test.sh § LATER is corrected to tests/x.test.sh § MET~replaced by a later correction~the design was written before the suite
AC-9.2: tests/x.test.sh § LATER is corrected to tests/x.test.sh § MET~waiting~said again" "$(et_facts | cut -d'~' -f1,2,4)"
expect_eq "ET-10 the approved plan is as it was: its row names the section it named" "1" "$(/usr/bin/grep -c 'AC-9.2 .* new § LATER' "$PAH_PLAN")"

section "§CRITERION-RECORD: one record proves one criterion, and none turns a refuted one back to met"
# fails-when: the proof is written without the criterion's id; the record's own word is taken for its figures, or a target
# for the approved one; a record of another version is taken; a walk, a waiver or a record meets a
# criterion a review refuted; or the command a refusal names rules nothing.
pah_world criterion "" 0; CR_DIR="$PAH_P/.bionic/docs/record/wave-01-fixture"; CR_LOG="$(co_log "$PAH_P")"
pah_past lib/cr.sh; CR_OLD="$(fixture_git "$PAH_P-wave" rev-parse HEAD~1)"; CR_H="$PAH_H"; pah_past docs/cr.md
awk '{ print } index($0, "| Requirement | Approach | Criterion |") == 1 { h = 1; next }
  h == 1 && /^\|---/ { h = 2
    print "| REQ-9 | the clock | AC-9.1 | measure | `tools/speed.sh` → a tick starts at or under 5 programs | it reds |"
    print "| REQ-9 | the clock | AC-9.2 | measure | `tools/speed.sh` → every case under 1,490 s | it reds |"
    print "| REQ-9 | the clock | AC-9.3 | measure | `tools/speed.sh` → no case runs over 300 s | it reds |"
    print "| REQ-9 | the clock | AC-9.4 | measure | `tools/speed.sh` → the wait is short | it reds |" }' \
  "$PAH_PLAN" > "$PAH_PLAN.n" && mv "$PAH_PLAN.n" "$PAH_PLAN"
seal_fixture "$PAH_PLAN" "$CR_LOG"; ( in_fixture "$PAH_P" || exit 1; bound_marker "$PAH_P" pah-cr "$PAH_PLAN" )
cr_ev() { LOG_AT=2026-10-04T16:00:00Z bash -c '. "$1/proof.sh"; p="$2"; shift 2; proof_event "$p" "$@"' _ "$PAH_LIB" "$PAH_PLAN" "$@"; }
cr_cells() { ( in_fixture "$PAH_P" || exit 9; pah_fn "$PAH_LIB" _proof_ask "$PAH_PLAN" reader_cells "$PAH_PLAN" ) | awk -F'\037' '{ printf "%s%s=%s:%s", (n++ ? " " : ""), $1, $2, $5 }'; }
cr_rec() { local f="$1"; shift; printf '%s\n' "$@" > "$CR_DIR/$f.md"; }  # <name> <line>...
# cr_add <criterion> <name> -> its exit, whether the run's log grew, and the refusal between the record's name and its end
cr_add() {
  local n; n="$(cksum < "$CR_LOG")"
  pah_poke "$PAH_P" pah-cr proof-add criterion "$1" "record/wave-01-fixture/$2.md"
  printf '%s|%s|%s' "$PAH_RC" "$([ "$n" = "$(cksum < "$CR_LOG")" ] && echo same || echo grew)" "$(sed -n 's/^.*REFUSED — //p' <<< "$PAH_OUT" | sed "s#^the record record/wave-01-fixture/$2.md ##; s/ Fix: measure or correct it, then bash .*proof-add criterion <AC-id> <record>$//")"
}
CR_WAS="$(cr_cells)"
expect_contains "CR-0 precondition: the four measured criteria wait" "AC-9.1=pending: AC-9.2=pending: AC-9.3=pending: AC-9.4=pending:" "$CR_WAS"
cr_rec good "What was measured." "criterion: AC-9.1" "head: $CR_H" "target: at most 5 programs" "measured: 4 programs" "result: met"
expect_eq "CR-1 AC-12.1 a full record is taken (exit 0) at the version it measured, documents alone past it" "0|grew|" "$(cr_add AC-9.1 good)"
[ "$PAH_RC" = 0 ] || printf '      the verb said: %s\n' "$PAH_OUT"
expect_eq "CR-1b AC-12.1 …that criterion reads met by the record, and no other changes" \
  "${CR_WAS/AC-9.1=pending:/AC-9.1=discharged:record/wave-01-fixture/good.md}" "$(cr_cells)"
expect_eq "CR-1c …by one proof holding the criterion, the version, the record and the figures" "1" \
  "$(/usr/bin/grep -c "^run/v1|ev=proof|ac=AC-9.1|head=$CR_H|evidence=record/wave-01-fixture/good.md|target=at most 5 programs|measured=4 programs|result=met|at=" "$CR_LOG")"
# cr_bad <label> <criterion> <the refusal> <line>...: the second criterion's good record with those lines in place of its own, refused so, nothing written
cr_bad() {
  local what="$1" ac="$2" want="$3" l k r="criterion: AC-9.2|head: $CR_H|target: under 1,490 s|measured: 1,480 s|result: met|"; shift 3
  for l; do k="${l%%:*}"; r="|$r"; r="${r%%"|$k: "*}|${l#-*}|${r#*"|$k: "*|}"; r="${r#|}"; done
  tr '|' '\n' <<< "$r" > "$CR_DIR/bad.md"
  expect_eq "$what" "1|same|$want" "$(cr_add "$ac" bad)"
}
cr_bad "CR-2 AC-12.2 a record of a version code changed since is refused, nothing written" AC-9.2 \
  "measured $CR_OLD, and the working head $(fixture_git "$PAH_P-wave" rev-parse --short=12 HEAD) does not stand on it: code changed since, or it is no commit of the branch. Nothing is written." "head: $CR_OLD"
cr_bad "CR-3 AC-12.2 …one that names no criterion" AC-9.2 "carries no criterion: line. Nothing is written." "criterion: "
cr_bad "CR-3b …one that names another" AC-9.2 "names the criterion AC-9.1, not AC-9.2. Nothing is written." "criterion: AC-9.1"
cr_bad "CR-4 AC-12.2 …one whose measurement misses its target, as it says" AC-9.2 "misses its target: measured 1,500 s, target under 1,490 s. Nothing is written." "measured: 1,500 s" "result: missed"
cr_bad "CR-4b …under is not at: the target's own number misses it" AC-9.2 "misses its target: measured 1490 s, target under 1,490 s. Nothing is written." "measured: 1490 s" "result: missed"
cr_bad "CR-5 AC-12.2 …one whose result: says met beside figures that miss" AC-9.2 "says result: met, and its measured 1,500 s misses the target under 1,490 s. Nothing is written." "measured: 1,500 s"
cr_bad "CR-6 …one whose target is not the approved row's" AC-9.2 'gives the target "under 1,600 s", and the approved Test design row says under 1490 s. Nothing is written.' "target: under 1,600 s"
cr_bad "CR-6b …nor is another comparison with the same number" AC-9.2 'gives the target "at most 1490 s", and the approved Test design row says under 1490 s. Nothing is written.' "target: at most 1490 s"
cr_bad "CR-7 …a target that is no comparison" AC-9.2 'gives the target "1,490 s", which cannot be compared: write at most, at least, under or over, and one number. Nothing is written.' "target: 1,490 s"
cr_bad "CR-7b …a measured value in another unit" AC-9.2 'gives the measured value "24 min", which cannot be compared with its target: write one number, in the unit of the target. Nothing is written.' "measured: 24 min"
cr_bad "CR-7c …a row that states its target in the negative" AC-9.3 "has no approved target to meet: the Test design row of AC-9.3 states more than one, or one in the negative. Nothing is written." \
  "criterion: AC-9.3" "target: over 300 s" "measured: 310 s"
cr_bad "CR-7d …a row that states none" AC-9.4 "has no approved target to meet: the Test design row of AC-9.4 states none. Nothing is written." "criterion: AC-9.4"
cr_bad "CR-8 …one with no head:" AC-9.2 "carries no head: line. Nothing is written." "head: "
expect_eq "CR-9 …and after them all only the first criterion reads met" "${CR_WAS/AC-9.1=pending:/AC-9.1=discharged:record/wave-01-fixture/good.md}" "$(cr_cells)"

cr_ev kind=review "head=$CR_H" evidence=record/wave-01-fixture/ev-cr.md question=evidence reader=cr result=flag scope=piece
for k in 1 2; do cr_ev kind=verdict "ac=AC-9.$k" verdict=REFUTED "head=$CR_H" evidence=record/wave-01-fixture/ev-cr.md; done; seal_fixture "$PAH_PLAN" "$CR_LOG"
cr_two() { cr_cells | tr ' ' '\n' | /usr/bin/grep -E '^AC-9\.[12]=' | paste -sd' ' -; }
expect_eq "CR-10 a review refutes both: the proven one reads refuted" "AC-9.1=refuted:record/wave-01-fixture/good.md AC-9.2=pending:" "$(cr_two)"
cr_ruled() { bash -c '. "$1/walls.sh" && DOCS_ROOT="$2" && matrix_row_ruled TM "$3" REFUTED "" 0 record/wave-01-fixture/good.md; echo $?' _ "$PAH_LIB" "$PAH_P/.bionic/docs" "$1"; }
expect_eq "CR-10b the gate takes a measure's record for its ruling, and never one a review refuted" "0|1" "$(cr_ruled discharged)|$(cr_ruled refuted)"
CR_OUT="Nothing is written. Fix: it reads met once a fix has landed and a later review has read it again, or once the person rules its cause: session-poker.sh finding-move record/wave-01-fixture/ev-cr.md#AC-9.1 defer --why '<why>' --starter person."
expect_eq "CR-11 AC-12.2 a full record for a criterion a review refuted is refused, naming what ends it, nothing written" \
  "1|same|AC-9.1 stands refuted by record/wave-01-fixture/ev-cr.md. $CR_OUT" "$(cr_add AC-9.1 good)"
cr_sum() { /usr/bin/grep -v '^run/v1|ev=asked|' "$CR_LOG" | cksum; }   # the prompt the person sees leaves its own line
CR_SUM="$(cr_sum)"; pah_poke "$PAH_P" pah-cr waive AC-9.1 --why 'it is close enough'
expect_eq "CR-12 …and so is its waiver" "1|$CR_SUM|yes" "$PAH_RC|$(cr_sum)|$(/usr/bin/grep -qF "REFUSED — AC-9.1 stands refuted by record/wave-01-fixture/ev-cr.md. $CR_OUT" <<< "$PAH_OUT" && echo yes)"
{ printf '# the walk\n\nhead: %s\n\n| AC | verdict | why |\n|---|---|---|\n' "$CR_H"
  tr ' ' '\n' <<< "$CR_WAS" | sed 's/=.*//' | awk 'NF { print "| " $0 " | " ($0 == "AC-9.3" || $0 == "AC-9.4" ? "UNVERIFIABLE" : "CONFIRMED") " | seen |" }'; printf '\nverdict: CONFIRMED — seen\n'; } > "$CR_DIR/walk-cr.md"
pah_poke "$PAH_P" pah-cr proof-add walk record/wave-01-fixture/walk-cr.md
expect_eq "CR-13 AC-12.2 a walk that confirms both registers (exit 0) and leaves them refuted" \
  "0|AC-9.1=refuted:record/wave-01-fixture/walk-cr.md AC-9.2=refuted:record/wave-01-fixture/walk-cr.md" "$PAH_RC|$(cr_two)"
CR_SAID="$PAH_OUT"
pah_poke "$PAH_P" pah-cr waive AC-9.1 --why 'it is close enough'
CR_CMD="$(sed -n "s/.*session-poker.sh \(finding-move .*\) --why '<why>' --starter person\.$/\1/p" <<< "$PAH_OUT")"; read -ra CR_CMD <<< "$CR_CMD"
CR_SUM="$(cr_sum)"; CR_NO=""
for k in "defer --why x" "fix --why x --starter person"; do pah_poke "$PAH_P" pah-cr finding-move "${CR_CMD[1]:-none}" $k; CR_NO="$CR_NO$PAH_RC "; done
pah_poke "$PAH_P" pah-cr finding-move "${CR_CMD[1]%AC-9.1}AC-9.3" defer --why x --starter person
expect_eq "CR-14 the ruling the refusal names is the person's alone and on that criterion alone: the lead's word, a call to fix and one on a criterion it did not refute are refused, nothing written" \
  "2 2 1|$CR_SUM" "$CR_NO$PAH_RC|$(cr_sum)"
pah_poke "$PAH_P" pah-cr "${CR_CMD[@]}" --why 'the clock is close enough' --starter person
expect_eq "CR-15 …and typed as it reads, it ends the refutation: that criterion is waived naming what it rules, the other stands refuted" \
  "0|AC-9.1=discharged: AC-9.2=refuted:record/wave-01-fixture/walk-cr.md|1" "$PAH_RC|$(cr_two)|$(/usr/bin/grep -c '|ev=waiver|ac=AC-9.1|.*|why=the clock is close enough|via=record/wave-01-fixture/ev-cr.md#AC-9.1|' "$CR_LOG")"
[ "$PAH_RC" = 0 ] || printf '      the verb said: %s\n' "$PAH_OUT"
PAH_OUT="$CR_SAID"
expect_contains "CR-13b …and says so" "; confirmed here and still refuted, as a review found: AC-9.1; AC-9.2; it reads met once a fix has landed" "$PAH_OUT"

section "§PROVEN-READ: the version the follower names proven is read off the one list of whole runs, inherited reds out"
# fails-when: follow_proven keeps a list of its own, so it passes over a run whose only red is inherited, or takes one
# that owes a red, and names proven another version than the judge's list does.
pah_world proven "" 0; PV_F="$PAH_F"
pv_run() {  # <head> <owed> <hour> -> a whole run's proof at <head> that left <owed> red
  LOG_AT="2026-10-04T$3:00:00Z" bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_event "$2" kind=regression "head=$3" "evidence=record/wave-01-fixture/regression-run-$3.log" "owed=$4"' \
    _ "$PAH_LIB" "$PAH_PLAN" "$1" "$2"
}
pah_past payload/scripts/x.sh; PV_B="$PAH_H"; pv_run "$PV_B" b.test.sh 13
printf 'run/v1|ev=proof|kind=inherited|head=%s|evidence=record/wave-01-fixture/i-b.log|suite=b.test.sh|base=%s|at=2026-10-04T13:30:00Z\n' "$PV_B" "$PV_F" >> "$(co_log "$PAH_P")"
seal_fixture "$PAH_PLAN" "$PAH_P/$LOG_REL"
pah_past payload/scripts/y.sh; PV_C="$PAH_H"; pv_run "$PV_C" c.test.sh 14
pah_past payload/scripts/z.sh
pv_proven() {  # [<a definition that stands in for one of the library's>] -> the version named proven at the head
  ( in_fixture "$PAH_P" || exit 9
    bash -c '. "$1/follow.sh" && . "$1/proof.sh" && eval "$4" && follow_proven "$2" "$3" "$5"' _ "$PAH_LIB" "$PAH_PLAN" "$PAH_P" "${1:-:}" "$PAH_H" )
}
expect_eq "PV-1 precondition: three whole runs, newest first, the red of the middle one inherited, and the head past each by code" \
  "$PV_C c.test.sh|$PV_B -|$PV_F -|covered no" \
  "$(pah_fn "$PAH_LIB" _proof_whole_runs "$PAH_PLAN" | tr '\t\n' ' |')covered $(pah_fn "$PAH_LIB" proof_covered "$PAH_PLAN" "$PAH_P" "$PAH_H" && echo yes || echo no)"
expect_eq "PV-2 the run whose only red is inherited proves its version; the newer one, owing a red of its own, does not" "$PV_B" "$(pv_proven)"
expect_eq "PV-3 …and with the list's one reader saying otherwise, the version named is what it says: the run it lists owing nothing" "$PV_F" \
  "$(pv_proven "_proof_whole_runs() { printf '%s\\t%s\\n' $PV_C c.test.sh $PV_B b.test.sh $PV_F -; }")"

section "§LOAD: a library that loaded the record's fields alone leaves the proof readers whole"
# fails-when: proof.sh takes a loaded fields.sh as the sign that line.sh is loaded, so a reader after it finds no
# line_held and answers nothing: an open debt is read as none.
LD_W="$SANDBOX/load-world"; mkdir -p "$LD_W" && git -C "$LD_W" init -q
LD_P="$(plan_fixture --current 4 "$LD_W/.bionic/docs/plans/epic-99/w.plan.md" wave)"
LD_REC="$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_debt_record "$2" "$3"' _ "$PAH_LIB" "$LD_P" "$LD_W")"
bash -c '. "$1/log.sh" && RUN_LOG="$2" LOG_AT=2026-12-01T00:00:00Z log_append admitted id=d1 suite=a.test.sh token=approval:go' _ "$PAH_LIB" "$LD_REC"
ld_read() { bash -c '[ -z "$3" ] || . "$1/fields.sh"; . "$1/run.sh" && . "$1/proof.sh" && proof_debts_read "$2"' _ "$PAH_LIB" "$LD_REC" "${1:-}" 2>&1; }
expect_eq "LD-1 precondition: the open debt reads with proof.sh loaded first" "a.test.sh	approval:go	2026-12-01T00:00:00Z" "$(ld_read)"
expect_eq "LD-2 …and the same with fields.sh loaded before it" "$(ld_read)" "$(ld_read fields)"

section "§FIELDS: several keys of a line are read in one walk by the one-key reader's rule"
# fails-when: line_fields_v leaves an absent key set, takes a later field, skips the first, cuts a value at its second =,
# or a newline does not split.
LF="$(. "$PAH_LIB/fields.sh"; X_a=old; line_fields_v X_ $'k=1|e=\nv=a=b|k=2' k e v a; echo "$X_k|${X_e-no}|$X_v|${X_a-no}")"
expect_eq "LF-1 first field and match, empty apart from absent, = kept, newline splits" "1||a=b|no" "$LF"

finish
