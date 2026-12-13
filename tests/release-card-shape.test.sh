#!/bin/bash
# tests/release-card-shape.test.sh — the release approval card drawn over a real run: the 2.9.0 run, frozen at the instant
# its card was drawn (tests/lib/frozen-run.sh, tests/fixtures/run-2.9.0).
#
#   §BASELINE  the card the code draws over the frozen run equals the kept text, card.txt beside the fixture; the preview's
#              write lands in the scratch copy, never in the fixture.
#   §KINDS     card.sh's one table of kinds names each kind's section, form and reader, in fewer than 35 rows; a counted
#              kind is one line, its number the record's, and its list in record/<wave>/release-facts.md; a kind the
#              table lacks is recorded and not drawn, the raw hand-holds line among them; a finding two passes raised
#              is listed once; a finding with no sentence is counted; a goal its record calls met reads reached.
#
# FIXTURE FIDELITY: measured, not synthesized. The fixture is the 2.9.0 run's own log cut at 2026-12-12T18:19:23Z, its plan, its
# specs and the eighteen record files the card reads (the evidence the log's proofs cite and the three goal records); with
# the whole record folder in their place the card drawn is the same. The 2.8.0 code drawn over the same copy gives the card
# the person approved, but for the lines that read the plan's approved text, which was not kept: the plan as it stands is
# taken as approved, so the card says the plan is unchanged since its approval.
# ANTI-VACUITY: BASE-1 proves the draw printed a card with the run's title before BASE-3 compares it; BASE-2's absence in the
# fixture sits beside the same file's presence in the copy. KIND-0 proves the table and the record are read before any
# case reads them; KIND-2's three counted kinds, read through the same extractor, stand beside KIND-3's empty answer and
# KIND-4's absent lines; KIND-5, KIND-8 and KIND-9 each pair an absence on the card with a presence in the record.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/frozen-run.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/release-card-shape.XXXXXX")" && pwd -P)"
trap 'rm -rf "$SANDBOX"' EXIT
FR="$SANDBOX/frozen"; mkdir -p "$FR"
FR_REC="$FR/bionic/.bionic/docs/record/wave-60-read-the-log"
frozen_run "$FR" || { echo "release-card-shape: the frozen run was not built" >&2; exit 1; }

section "BASELINE: the card drawn over the frozen 2.9.0 run equals the kept text"
# fails-when: the copy stands anywhere but the card's head, or keeps a remote a draw could reach; the preview writes into the
# kept fixture; the card's code draws other text over the same run, so a change to the card's shape lands unseen.
expect_eq "BASE-0 precondition: the copy's working branch is at the card's head, main at the run's base, and no remote" \
  "$FR_HEAD|$FR_BASE|0" \
  "$(git -C "$FR/bionic" rev-parse HEAD)|$(git -C "$FR/bionic" rev-parse main)|$(git -C "$FR/bionic" remote | /usr/bin/grep -c .)"
frozen_draw "$FR" --preview > "$SANDBOX/card.out" 2> "$SANDBOX/card.err"; BASE_RC=$?
expect_eq "BASE-1 the preview draws, exit 0, its first line the card's title at the head" \
  "0|yes" "$BASE_RC|$(head -1 "$SANDBOX/card.out" | /usr/bin/grep -q '^Release approval · bionic 2\.9\.0 · .* · head 37a5cc9b · ' && echo yes)"
expect_eq "BASE-2 the preview's list of hand acts is written in the copy and not in the fixture" "yes|no" \
  "$([ -f "$FR_REC/hand-acts.md" ] && echo yes || echo no)|$([ -f "$FR_FIXTURE/bionic/docs/record/wave-60-read-the-log/hand-acts.md" ] && echo yes || echo no)"
BASE_KEPT="$FR_FIXTURE/card.txt"
expect_eq "BASE-3 the card equals the kept baseline, line for line" \
  "$(cksum < "$BASE_KEPT" 2>/dev/null)" "$(cksum < "$SANDBOX/card.out")"
cmp -s "$BASE_KEPT" "$SANDBOX/card.out" || diff "$BASE_KEPT" "$SANDBOX/card.out" 2>&1 | head -40

section "KINDS: one table of kinds; a kind that is no decision or reason is one count line and its list in the record"
# fails-when: the card prints one line per event of a kind that is no decision or reason, or a count line whose number is not
# its record's; the raw hand-holds line is drawn; the table holds a row of no known form or with no reader, or 35 rows or
# more; a fact of a kind the table lacks is drawn or not recorded; a finding two passes raised is listed twice; a finding
# with no sentence prints a line saying so; a goal its record calls met reads as holding no verdict.
CARD_SH="$BIONIC_SCRIPTS_DIR/payload/scripts/card.sh"
KINDS="$(bash "$CARD_SH" release-kinds 2>/dev/null)"
KREC="$FR_REC/release-facts.md"; KREC_NAME="record/wave-60-read-the-log/release-facts.md"
expect_eq "KIND-0 precondition: the table prints, the draw wrote its record, and the record holds the overrun section" "yes|yes|yes" \
  "$([ -n "$KINDS" ] && echo yes)|$([ -f "$KREC" ] && echo yes)|$(/usr/bin/grep -q '^## overrun' "$KREC" 2>/dev/null && echo yes)"
# rec_entries <kind> -> the entries the record lists under the kind's section
rec_entries() { awk -v k="$1" '/^## / { f = ($2 == k) ; next } f && /^- / { print substr($0, 3) }' "$KREC" 2>/dev/null; }
expect_eq "KIND-1 AC-9.3 AC-9.4 every row names a section, a form of decision, reason or count, and a decision or approval that reads it; fewer than 35 rows" \
  "|yes" \
  "$(printf '%s\n' "$KINDS" | awk -F'\t' 'NF < 4 || $2 == "" || ($3 != "decision" && $3 != "reason" && $3 != "count") || $4 !~ /^(every decision|(approve|row|finding|waive):)/ { printf "%s ", $1 }')|$([ "$(printf '%s\n' "$KINDS" | /usr/bin/grep -c .)" -lt 35 ] && echo yes)"
# Each count kind with entries in the record is one line on the card: its number, its noun, the record's path.
KCOUNT="$(printf '%s\n' "$KINDS" | awk -F'\t' '$3 == "count"' | while IFS=$'\t' read -r k _ _ _ noun sum _; do
  e="$(rec_entries "$k")"; [ -n "$e" ] || continue
  if [ "$sum" = - ]; then n="$(printf '%s\n' "$e" | /usr/bin/grep -c .)"; else n="$(printf '%s\n' "$e" | awk '{ s += $1 } END { print s + 0 }')"; fi
  if [ "$n" = 1 ]; then w="${noun%%/*}"; else w="${noun#*/}"; fi
  printf '%s %s %s\n' "$k" "$n" "$(/usr/bin/grep -cxF -- "$n $w — $KREC_NAME" "$SANDBOX/card.out")"
done)"
expect_eq "KIND-2 the overruns, the calls and the slow suites are counted, each on one line (the extractor reads real output)" \
  "call 15 1|overrun 46 1|slow-suite 2 1" \
  "$(printf '%s\n' "$KCOUNT" | /usr/bin/grep -E '^(overrun|call|slow-suite) ' | paste -sd'|' -)"
expect_eq "KIND-3 AC-9.1 every count kind the record lists prints exactly one line, its number the record's" "" \
  "$(printf '%s\n' "$KCOUNT" | awk 'NF && $3 != 1 { printf "%s ", $0 }')"
expect_eq "KIND-4 AC-9.1 no event of a counted kind prints its own line: no overrun, call or slow-suite line" "0|0|0" \
  "$(/usr/bin/grep -c '^overrun: ' "$SANDBOX/card.out")|$(/usr/bin/grep -c '^call r' "$SANDBOX/card.out")|$(/usr/bin/grep -c '^slow ' "$SANDBOX/card.out")"
expect_eq "KIND-5 AC-9.2 the raw hand-holds line is in the record and not on the card" "1|0" \
  "$(rec_entries handholds | /usr/bin/grep -c '^hand-holds: total=')|$(/usr/bin/grep -c '^hand-holds:' "$SANDBOX/card.out")"
KU_REC="$SANDBOX/unlisted-facts.md"
KU_OUT="$(printf 'title\tP\t1\tMon\tabc12345\t1\t1\nzzz-unlisted\tan odd fact\nzzz-unlisted\ta second odd fact\n' | bash "$CARD_SH" release "$KU_REC" record/x/release-facts.md 2>&1)"; KU_RC=$?
expect_eq "KIND-6 AC-9.3 the facts of a kind the table lacks are written to the record, each of them, and not drawn (rc, the title drawn, the facts drawn, recorded)" \
  "0|1|0|2" \
  "$KU_RC|$(printf '%s\n' "$KU_OUT" | /usr/bin/grep -c '^Release approval · P 1 ')|$(printf '%s\n' "$KU_OUT" | /usr/bin/grep -c 'odd fact')|$(awk '/^## zzz-unlisted/ { f = 1; next } /^## / { f = 0 } f && /^- (an|a second) odd fact$/' "$KU_REC" 2>/dev/null | /usr/bin/grep -c .)"
KW_FACTS="$(printf 'title\tP\t1\tMon\tabc12345\t1\t1\noverrun\truns\t7\t5\trow T4\n')"
kw_draw() {  # <record path> -> `<rc>|<count lines drawn>|<lines on stderr>` for the planted overrun drawn against that record
  local o e rc
  o="$(printf '%s\n' "$KW_FACTS" | bash "$CARD_SH" release "$1" record/x/release-facts.md 2>"$SANDBOX/kw.err")"; rc=$?
  printf '%s|%s|%s' "$rc" "$(printf '%s\n' "$o" | /usr/bin/grep -cx '1 allowance overrun — record/x/release-facts.md')" "$(/usr/bin/grep -c . "$SANDBOX/kw.err")"
}
ln -s /dev/null "$SANDBOX/kw-link.md"
expect_eq "KIND-11 a record that cannot be written, a link or a missing folder, still draws its counts and says so once on stderr, as a written one draws them silently" \
  "0|1|0 0|1|1 0|1|1" "$(kw_draw "$SANDBOX/kw.md") $(kw_draw "$SANDBOX/kw-link.md") $(kw_draw "$SANDBOX/no-such-folder/kw.md")"
expect_eq "KIND-7 the table holds no row for the raw hand-holds line, and a decision is drawn with its default, never the dead default none" "0|1|0" \
  "$(printf '%s\n' "$KINDS" | /usr/bin/grep -c '^handholds	')|$(/usr/bin/grep -c '· default: \${RL_DLAB' "$CARD_SH")|$(/usr/bin/grep -c 'default: none' "$CARD_SH")"
# The evidence piece pass and the evidence whole pass both raise the version the close's check prints.
KD_T="the release landing changes the version the close's check prints"
expect_eq "KIND-8 AC-10.1 a finding the piece and the whole pass raised is listed once, in the record and not on the card twice" "1|0" \
  "$(/usr/bin/grep -cF -- "$KD_T" "$KREC" 2>/dev/null)|$([ "$(/usr/bin/grep -cF -- "$KD_T" "$SANDBOX/card.out")" -gt 1 ] && echo 2 || echo 0)"
KN="$(rec_entries finding-unstated | /usr/bin/grep -c .)"
expect_eq "KIND-9 AC-10.2 the findings with no sentence are counted on one line and no line says a finding states no sentence" "yes|1|0" \
  "$([ "$KN" -gt 0 ] && echo yes)|$(/usr/bin/grep -cx "$KN findings\{0,1\} with no sentence — $KREC_NAME" "$SANDBOX/card.out")|$(/usr/bin/grep -c 'states no sentence' "$SANDBOX/card.out")"
expect_eq "KIND-10 AC-11.1 the three goals their records call met read reached: 9 of 9, and none holds no verdict" "1|0" \
  "$(/usr/bin/grep -cx 'Goals — 9 of 9 reached' "$SANDBOX/card.out")|$(/usr/bin/grep -c 'no verdict yet' "$SANDBOX/card.out")"

finish
