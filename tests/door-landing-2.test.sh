#!/bin/bash
# tests/door-landing-2.test.sh — the door-landing suite's second part: the release row landed by hand, and a row landed
# past it. The design and the fixture's posture are in tests/door-landing.test.sh's header; the fixture and the helpers
# both parts call are tests/door-landing.prelude.sh.
#
#   §LAND    a library row and then the release row land by hand. The release row carries the CHANGELOG entry
#            whose landing numbers `release-note` rendered and plugin.json at the version, so it is the carrier
#            the check must exempt: the landing publishes, the second run of the check passes and the plan row is
#            written, both runs are the judge's copy in a landing tree, and the release-check verb at the landed head says the
#            numbers agree. The same landings under a copy whose carrier test quits at its match (`grep -qxF`)
#            leave the plan unwritten and the verb red; with a CHANGELOG that fits a pipe's buffer the same mutant
#            passes, so the size of the real file is what these rows exercise.
#   §RERENDER a fix row lands by hand past the landed release row: the line commits the refreshed landing numbers
#            on the working branch as its own commit, so the release check at the new head passes and the block
#            equals what `release-note` renders for the head and instant it names. With the renderer refusing
#            the plan, the landing is refused in the renderer's words and the branch does not move. While the
#            release row is open, a landing leaves CHANGELOG.md as it was.
#
# pins: tests/lib/door.sh tests/lib/release-check.sh tests/lib/name-scan.sh tests/door-landing.prelude.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/door-landing.prelude.sh"

dl_plan_line() { /usr/bin/grep -E "^\\| $2 \\|" "$1/$DOOR_PLAN_REL" 2>/dev/null; }   # <root> <row> -> its Tasks row
# dl_mutant <root> — the carrier test planted back as a reader that quits at its match, committed as the head.
dl_mutant() {
  _door_inside "$1" || return 1
  sed -i.orig 's|/usr/bin/grep -xF -- "\$2" >/dev/null|/usr/bin/grep -qxF -- "$2"|' "$1/tests/lib/release-check.sh" \
    && rm -f "$1/tests/lib/release-check.sh.orig" && dl_commit "$1" "the carrier test quits at its match"
}

section "§LAND: the release row lands by hand with the real changelog, and the check passes at the landed head"

read -r DL DL_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/land")
EOF
dl_lib_row "$DL"
expect_eq "(l0) precondition: the library row T1 lands by hand first, so the record holds a landing" "0" "$DOOR_RC"
DL_H1="$(dl_head "$DL")"
dl_release_row "$DL"
DL_OUT="$DOOR_OUT"; DL_RC="$DOOR_RC"; DL_H2="$(dl_head "$DL")"
expect_eq "(l1) land --by-hand of the release row exits 0" "0" "$DL_RC"
expect_contains "(l1b) …LANDED onto the working branch" "LANDED branch=wt/T2 onto=wave/x" "$DL_OUT"
expect_eq "(l2) the working branch moved to a merge of the release row's head onto the head before it" \
  "$DL_H1 $DL_P2_HEAD" "$(git -C "$DL" rev-parse "$DL_H2^1" "$DL_H2^2" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
expect_contains "(l3) the record holds the release row's published landing, by hand" \
  "run/v1|ev=published|row=T2|commit=$DL_H2|kind=hand|" "$(dl_record "$DL")"
expect_regex "(l4) the T2 row stands in the plan" "^\\| T2 \\| " "$(dl_plan_line "$DL" T2)"
expect_absent "(l4a) …untouched by its landing" "landed" "$(dl_plan_line "$DL" T2)"
expect_absent "(l4b) …and the door printed no unwritten plan" "PLAN-UNWRITTEN" "$DL_OUT"
expect_eq "(l4c) each hand landing's event names the judge, and the library row's the file of the check it changes" \
  "judged-by=$(dl_release "$DL" | cut -c1-12)|judged-by=$(dl_release "$DL" | cut -c1-12) changed-here=payload/scripts/lib/said.sh" "$(dl_judged "$DL" T2)|$(dl_judged "$DL" T1)"
DL_SEEN="$(door_seen)"
expect_eq "(l5) the check ran once, before the fast-forward" "1" \
  "$(printf '%s\n' "$DL_SEEN" | /usr/bin/grep -c '^pwd=')"
expect_eq "(l5b) …the judge's copy, in a landing tree" "1 1" "$(dl_seen_judge "$DL")"
door_run "$DL" bash "$DOOR_POKER" release-check
expect_eq "(l6) session-poker.sh release-check at the landed head exits 0" "0" "$DOOR_RC"
DL_LOG="$DL/.bionic/docs/record/wave-x/release-check-$DL_H2.log"
expect_contains "(l7) …its log is the landed head's, with rc 0" "head=$DL_H2 rc=0" "$(cat "$DL_LOG" 2>/dev/null)"
expect_contains "(l7b) …and the landing numbers agree with the report" \
  "landing-numbers: $DOOR_VERSION agrees with the landing report at ${DL_H1:0:12}" "$(cat "$DL_LOG" 2>/dev/null)"
expect_contains "(l7c) …and the name scan is clean over the release range" "hits=0" "$(cat "$DL_LOG" 2>/dev/null)"
expect_eq "(l7d) …the verb's run is the judge's copy too" "2 2" "$(dl_seen_judge "$DL")"

# The carrier test planted back as `grep -qxF`: on the real changelog the reader quits far past a pipe's buffer, the
# writer dies of SIGPIPE, and pipefail makes the test false.
read -r DM DM_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/mutant")
EOF
dl_mutant "$DM" && dl_judge_at "$DM"
expect_eq "(lm0) MUTANT precondition: the committed check's carrier test is the quitting reader" "1" \
  "$(git -C "$DM" show HEAD:tests/lib/release-check.sh | /usr/bin/grep -c 'grep -qxF -- "\$2"$')"
dl_lib_row "$DM" in-place
DM_H1="$(dl_head "$DM")"
dl_release_row "$DM"
DM_OUT="$DOOR_OUT"; DM_H2="$(dl_head "$DM")"
expect_eq "(lm1) MUTANT the mutant ran: the plan's base is the mutant, and its one run is its copy in a landing tree" \
  "$(git -C "$DM" rev-parse "$DM_H1^1" 2>/dev/null) 1 1" "$(sed -n 's/^base-sha: //p' "$DM/$DOOR_PLAN_REL") $(dl_seen_judge "$DM")"
dl_check "$DM" "$DM_H0" "$DM_H2"
expect_eq "(lm3) MUTANT the declared check at the landed head is red" "1" "$DOOR_RC"
expect_contains "(lm3b) MUTANT …naming the carrier" "T2 landed after them at ${DM_H2:0:12}" "$DOOR_OUT"

read -r DS DS_H0 <<EOF
$(door_copy "$DW" "$WORLD_ROOT/small")
EOF
dl_mutant "$DS"
awk '/^## [0-9]/ { n++ } n < 2 && NR <= 40 { print }' "$DS/CHANGELOG.md" > "$DS/CHANGELOG.small" \
  && mv "$DS/CHANGELOG.small" "$DS/CHANGELOG.md" && dl_commit "$DS" "a changelog of a few lines" && dl_judge_at "$DS"
DS_SIZE="$(git -C "$DS" cat-file -s HEAD:CHANGELOG.md 2>/dev/null || echo 0)"
expect_true "(ls0) CONTROL precondition: the small changelog fits a pipe's buffer (${DS_SIZE} bytes)" \
  [ "$DS_SIZE" -gt 0 -a "$DS_SIZE" -lt 65536 ]
dl_lib_row "$DS" in-place
dl_release_row "$DS"
expect_contains "(ls1) CONTROL the same mutant passes the carrier when the changelog is small: T2 lands by hand" \
  "judged-by=" "$(dl_judged "$DS" T2)"
dl_check "$DS" "$DS_H0" "$(dl_head "$DS")"
expect_eq "(ls2) CONTROL …and the declared check at the landed head is green, so the red above is the file's size" "0" \
  "$DOOR_RC"
expect_contains "(ls2b) CONTROL …its numbers agreeing" "landing-numbers: $DOOR_VERSION agrees" "$DOOR_OUT"

section "§RERENDER: a row landing past the landed release has its release numbers rendered and committed by the line"

# dl_rr_world <dir> -> DR, DR_H0: a copy whose T2 is the release row and whose plan gains the fix row T3; with
# RR_RELEASE=1, T1 and T2 land by hand first (DR_T1_RC, DR_T2_RC, DR_H2).
dl_rr_world() {
  read -r DR DR_H0 <<EOF2
$(door_copy "$DW" "$WORLD_ROOT/$1")
EOF2
  awk '{ sub(/^\| T2 \| 4 \| doc \|/, "| T2 | 7 | doc |"); print }
    /^\| T2 \| 7 \| doc \|/ { print "| T3 | 4 | build | a fix after the release | — | 10 | REQ-1 | fix.sh | — |" }' "$DR/$DOOR_PLAN_REL" > "$DR/$DOOR_PLAN_REL.new" \
    && mv "$DR/$DOOR_PLAN_REL.new" "$DR/$DOOR_PLAN_REL" && RUN_LOG="$DR/.bionic/docs/record/wave-x/run.log" bash -c '. "$1/log.sh" && log_append dispatch row=T3 name=dw-T3' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" && seal_fixture "$DR/$DOOR_PLAN_REL"
  DR_T1_RC=-; DR_T2_RC=-; DR_H2="$DR_H0"
  [ "${RR_RELEASE:-0}" = 1 ] || return 0
  dl_lib_row "$DR"; DR_T1_RC="$DOOR_RC"
  dl_release_row "$DR"; DR_T2_RC="$DOOR_RC"; DR_H2="$(dl_head "$DR")"
}
# dl_fix_row <root> -> DL_P3, the fix row T3's tree, one code file, landed by hand.
dl_fix_row() {
  DL_P3="$(door_piece "$1" T3)" || return 1
  printf 'door_fixed() { :; }\n' > "$DL_P3/fix.sh" && dl_commit "$DL_P3" "the fix after the release" || return 1
  DL_P3_HEAD="$(git -C "$DL_P3" rev-parse HEAD)"
  door_land "$1" "$DL_P3"
}
# dl_numbers <root> <rev> -> the `### The landing numbers` entry part of CHANGELOG.md at <rev>, up to the next heading.
dl_numbers() {
  git -C "$1" show "$2:CHANGELOG.md" 2>/dev/null | awk -v v="## $DOOR_VERSION " '
    /^## / { inb = (index($0, v) == 1); inp = 0 }
    inb && /^### / { t = $0; sub(/[[:space:]]+$/, "", t); inp = (t == "### The landing numbers") }
    inb && inp'
}

RR_RELEASE=1 dl_rr_world rerender
expect_eq "(rr0) precondition: T2 is the release row and the plan holds T3; T1 and the release row landed by hand" \
  "1 1 0 0" "$(/usr/bin/grep -c '^| T2 | 7 | doc |' "$DR/$DOOR_PLAN_REL") $(/usr/bin/grep -c '^| T3 | 4 | build |' "$DR/$DOOR_PLAN_REL") $DR_T1_RC $DR_T2_RC"
DR_OLD="$(dl_numbers "$DR" "$DR_H2")"
expect_contains "(rr0b) precondition: the release head carries numbers rendered at the head before it" \
  "\`landing-report --rows\` at $(git -C "$DR" rev-parse "$DR_H2^1") on " "$DR_OLD"
dl_fix_row "$DR"
DR_OUT="$DOOR_OUT"; DR_RC="$DOOR_RC"; DR_H3="$(dl_head "$DR")"
DR_C3="$(git -C "$DR" rev-parse --verify -q "$DR_H3^1" 2>/dev/null)"
expect_eq "(rr1) the fix row lands by hand past the release (exit 0)" "0" "$DR_RC"
expect_contains "(rr1b) …onto the working branch" "LANDED branch=wt/T3 onto=wave/x" "$DR_OUT"
expect_eq "(rr1c) the head is one commit on the published candidate, the merge of the fix onto the release head" \
  "$DR_H2 $DL_P3_HEAD" "$(git -C "$DR" rev-parse "$DR_C3^1" "$DR_C3^2" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
DR_PUB="$(dl_published "$DR" T3)"
expect_contains "(rr1d) the record publishes the candidate" "run/v1|ev=published|row=T3|commit=$DR_C3|kind=hand|" "$DR_PUB"
expect_contains "(rr1e) …and names the numbers commit the line made" "|numbers=$DR_H3|" "$DR_PUB"
dl_check "$DR" "$DR_H0" "$DR_H3"
expect_eq "(rr2) the declared release check at the new head exits 0" "0" "$DOOR_RC"
expect_contains "(rr2b) …its numbers agree with the report at the published candidate" \
  "landing-numbers: $DOOR_VERSION agrees with the landing report at ${DR_C3:0:12}" "$DOOR_OUT"
expect_absent "(rr2c) …and no row landed after them" "landed after them" "$DOOR_OUT"
expect_contains "(rr2d) the landing names the judge that held it" "judged-by=" "$(dl_judged "$DR" T3)"
expect_absent "(rr2e) …and the door printed no unwritten plan" "PLAN-UNWRITTEN" "$DR_OUT"
DR_NEW="$(dl_numbers "$DR" "$DR_H3")"
DR_ON="$(printf '%s\n' "$DR_NEW" | sed -n 's/^`landing-report --rows` at [0-9a-f]* on \([0-9TZ:-]*\):$/\1/p')"
expect_contains "(rr3) the block at the working head names the published candidate" \
  "\`landing-report --rows\` at $DR_C3 on $DR_ON:" "$DR_NEW"
door_run "$DR" bash "$DOOR_POKER" release-note --at "$DR_C3" --on "${DR_ON:-none}" "$DR/$DOOR_PLAN_REL"
expect_eq "(rr3b) …and equals what release-note renders for that head and instant" "$DOOR_OUT" "$DR_NEW"
expect_ne "(rr3c) …which is not the block the release carried" "$DR_OLD" "$DR_NEW"
expect_eq "(rr4) the commit that wrote it is the line one: its author is the checkout's own, and its message says the line made it" \
  "$GIT_AUTHOR_NAME <$GIT_AUTHOR_EMAIL>|line: release numbers T3" "$(git -C "$DR" log -1 --format='%an <%ae>|%s' "$DR_H3")"
expect_eq "(rr4b) …and it changes CHANGELOG.md alone" "CHANGELOG.md" \
  "$(git -C "$DR" diff-tree --no-commit-id --name-only -r "$DR_H3")"
expect_eq "(rr4c) of the commits the landing brought, the line one is the only one to touch CHANGELOG.md" \
  "line: release numbers T3" "$(git -C "$DR" log --format=%s "$DR_H2..$DR_H3" -- CHANGELOG.md)"
expect_eq "(rr4d) …the piece wrote none of it" "" "$(git -C "$DR" log --format=%s "$DR_H2..$DL_P3_HEAD" -- CHANGELOG.md)"

RR_RELEASE=1 dl_rr_world rerender-fail
mv "$DR/$DOOR_PLAN_REL" "${DR}/${DOOR_PLAN_REL%.plan.md}.real.md" \
  && ln -s "$(basename "${DOOR_PLAN_REL%.plan.md}").real.md" "$DR/$DOOR_PLAN_REL" && seal_fixture "$DR/$DOOR_PLAN_REL"
expect_eq "(rr5) precondition: T1 and the release row landed, and the bound plan is now a link" "0 0 yes" \
  "$DR_T1_RC $DR_T2_RC $([ -L "$DR/$DOOR_PLAN_REL" ] && [ -f "$DR/$DOOR_PLAN_REL" ] && echo yes)"
dl_fix_row "$DR"
expect_eq "(rr5b) the fix row past the release is refused (exit 2) and the working branch does not move" "2 $DR_H2" \
  "$DOOR_RC $(dl_head "$DR")"
expect_contains "(rr5c) …in the words of the renderer" "no plan file at" "$DOOR_OUT"
expect_contains "(rr5d) …named as the numbers refusal" "REFUSED reason=numbers-unrendered row=T3" "$DOOR_OUT"
expect_contains "(rr5e) the log holds the fix row ready" "run/v1|ev=ready|row=T3|" "$(dl_record "$DR")"
expect_eq "(rr5f) …and never published" "" "$(dl_published "$DR" T3)"

dl_rr_world rerender-open
dl_fix_row "$DR"
DR_H3="$(dl_head "$DR")"
expect_eq "(rr6) with the release row open, the fix row lands by hand (exit 0) as the merge of its head" "0 $DL_P3_HEAD" \
  "$DOOR_RC $(git -C "$DR" rev-parse "$DR_H3^2" 2>/dev/null)"
DR_B0="$(git -C "$DR" rev-parse "$DR_H0:CHANGELOG.md" 2>/dev/null)"
expect_true "(rr6b) CHANGELOG.md is read at the head before the landing" [ -n "$DR_B0" ]
expect_eq "(rr6c) …and the head after it carries the same file" "$DR_B0" "$(git -C "$DR" rev-parse "$DR_H3:CHANGELOG.md" 2>/dev/null)"
DR_PUB="$(dl_published "$DR" T3)"
expect_contains "(rr6d) the record publishes the landing at the head" "run/v1|ev=published|row=T3|commit=$DR_H3|" "$DR_PUB"
expect_absent "(rr6e) …with no numbers commit" "numbers=" "$DR_PUB"

finish
