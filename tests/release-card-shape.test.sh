#!/bin/bash
# tests/release-card-shape.test.sh — the release approval card drawn over a real run: the 2.9.0 run, frozen at the instant
# its card was drawn (tests/lib/frozen-run.sh, tests/fixtures/run-2.9.0).
#
# Each section's `# fails-when:` line, under its title, names what its cases catch.
#
# FIXTURE FIDELITY: measured, not synthesized. The fixture is the 2.9.0 run's own log cut at 2026-12-12T18:19:23Z, its plan, its
# specs and the eighteen record files the card reads (the evidence the log's proofs cite and the three goal records); with
# the whole record folder in their place the card drawn is the same. The 2.8.0 code drawn over the same copy gives the card
# the person approved, but for the lines that read the plan's approved text, which was not kept: the plan as it stands is
# taken as approved, so the card says the plan is unchanged since its approval. The run owes one structure review past its
# last fix; the suite draws it early without that review, then lays one passing review and draws the kept card ready.
# ANTI-VACUITY: EARLY-0 proves the card is drawn early before EARLY-1 reads it, and EARLY-1 pairs each absence with a
# presence on the same card. BASE-1 proves the draw printed a card with the run's title before BASE-3 compares it; BASE-2 reads more than ten files
# before it finds none changed, and BASE-4's absence in the fixture sits beside the same files' presence in the copy. KIND-0 proves the table and the record are read before any
# case reads them; KIND-2's three counted kinds, read through the same extractor, stand beside KIND-3's empty answer and
# KIND-4's absent lines; KIND-5, KIND-8 and KIND-9 each pair an absence on the card with a presence in the record.
# OPEN-0 proves the three numbers are read before any shape case compares against them; OPEN-1 proves the extractor finds
# the seven decisions of the real card, and LEN-1 that it read the card whole; MUT-0 proves each altered copy holds what its
# case says before MUT-1 to MUT-3 read their refusals, and LEN-2, ANY-2 and ANY-5 show the same checks pass the cards drawn.
# ANY-0 proves the made run draws every decision and section before ANY-1 to ANY-5 read it; ANY-2 reads more than 20
# lines outside, and ANY-5 pairs each count line with the record's entries under its section.
# CELL-0 proves the spec's copy is read as written before CELL-2 reads a refusal of it; CELL-3 proves the decision
# extractor finds the kept card's decision before CELL-5 counts it over the shared cell.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/frozen-run.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/release-card-shape.XXXXXX")" && pwd -P)"
trap 'rm -rf "$SANDBOX"' EXIT
FR="$SANDBOX/frozen"; mkdir -p "$FR"
CARD_OUT="$SANDBOX/card.out"; ACT_OUT="$SANDBOX/act.out"; ANY_OUT="$SANDBOX/any.out"; AA_OUT="$SANDBOX/any-act.out"
gc() { /usr/bin/grep -c "$@"; }
gq() { /usr/bin/grep -q "$@"; }
FR_REC="$FR/bionic/.bionic/docs/record/wave-60-read-the-log"
frozen_run "$FR" || { echo "release-card-shape: the frozen run was not built" >&2; exit 1; }

section "EARLY: a card drawn before every review is read counts no criterion proved that the auditor left standing"
# fails-when: a card drawn early, holding none of the gate's settles, counts a criterion proved, or confirmed by the
# person, while the auditor's finding on it stands, or says every criterion is proved or waived.
EARLY_OUT="$SANDBOX/early.out"
frozen_draw "$FR" --preview > "$EARLY_OUT" 2> /dev/null
# early_line <pattern> -> how many lines of the early card open with it
early_line() { gc -E -- "^$1" "$EARLY_OUT"; }
expect_eq "EARLY-0 precondition: the kept run's card is drawn early, its structure review unread past the last fix" "1" \
  "$(early_line '- Not ready for your decisions: structure unregistered at 37a5cc9b\.$')"
expect_eq "EARLY-1 the acceptance line counts AC-12.1 and AC-33.3 not confirmed by the auditor and none confirmed by the person, and the bottom line names both not proved and never says every criterion is proved or waived" \
  "1|0|1|0" \
  "$(early_line '❔ acceptance — 81 of 86 criteria proved; 3 waived by you, 2 not confirmed by the auditor$')|$(gc 'confirmed by you' "$EARLY_OUT")|$(early_line '- 2 criteria not proved: AC-12\.1 and AC-33\.3')|$(early_line '- Every criterion is proved or waived')"

# The structure review the kept run owes past its last fix, laid as a run registers one: the critic's dispatch in the
# log, its record answering each check and each call, then proof-add. The card is then drawn ready.
FR_REVIEW=record/wave-60-read-the-log/critic-structure-4.md
{ printf 'reviewed: 0950c6e4d5623807350017b0000bb51459d5a3b4..%s\nquestion: structure\nresult: pass\nscope: piece\n' "$FR_HEAD"
  awk '/^- \*\*[a-z][a-z-]*\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/\*\*.*$/, "", s); print "check: " s " PASS read past the last fix" }' \
    "$BIONIC_SCRIPTS_DIR/payload/context/checks-structure.md"
  _fr_env "$FR" bash -c '. "$1/payload/scripts/lib/loader.sh" && bionic_need roster.sh calls_since && calls_since "$PWD/$2"' \
    _ "$BIONIC_SCRIPTS_DIR" "$FR_PLAN_REL" | cut -f1 | awk 'NF { print "call: " $1 " PASS read past the last fix" }'
  printf '\nfindings: 0\n'; } > "$FR/bionic/.bionic/docs/$FR_REVIEW"
_fr_env "$FR" bash -c '. "$1/tests/lib/run-log.sh" && . "$1/tests/lib/seal-fixture.sh" || exit 1
  plan="$PWD/$2"; log="$(run_log "$plan")" || exit 1
  printf "run/v1|ev=dispatch|row=T20|name=T20-r4|role=bionic:critic|session=8e3dfc64-3ec3-4afd-9580-d1ff3569e3b8|questions=structure|deliverable=.bionic/docs/%s|files=.bionic/docs/%s|at=2026-12-12T18:19:00Z\n" "$3" "$3" >> "$log"
  seal_fixture "$plan" "$log"' _ "$BIONIC_SCRIPTS_DIR" "$FR_PLAN_REL" "$FR_REVIEW"
_fr_env "$FR" bash "$BIONIC_HOOKS_DIR/session-poker.sh" proof-add review "$FR_REVIEW" --question structure --reader T20-r4 \
  > "$SANDBOX/review.out" 2>&1
expect_eq "EARLY-2 precondition: the structure review past the last fix is registered at the card's head, passing" "1" \
  "$(gc -F "kind=review head=$FR_HEAD evidence=$FR_REVIEW question=structure reader=T20-r4 result=pass" "$SANDBOX/review.out")"

_fr_env "$FR" bash -c '. "$1/tests/lib/resolve-roots.sh" && . "$1/tests/lib/rehearsal.sh" && rh_prove "$PWD/$2" "$3"' _ "$BIONIC_SCRIPTS_DIR" "$FR_PLAN_REL" "$FR_HEAD"

section "BASELINE: the card drawn over the frozen 2.9.0 run equals the kept text; a preview writes nothing, the acting draw its records"
# fails-when: the copy stands anywhere but the card's head, or keeps a remote a draw could reach; the card's code draws other
# text over the same run, so a change to the card's shape lands unseen; the preview writes a record; the acting draw none.
expect_eq "BASE-0 precondition: the copy's working branch is at the card's head, main at the run's base, and no remote" \
  "$FR_HEAD|$FR_BASE|0" \
  "$(git -C "$FR/bionic" rev-parse HEAD)|$(git -C "$FR/bionic" rev-parse main)|$(git -C "$FR/bionic" remote | gc .)"
# rec_state <folder> -> per file: its path, times and checksum
rec_state() { ( cd "$1" 2>/dev/null && find . -type f -exec stat -f '%N %m %c' {} + | LC_ALL=C sort && find . -type f -exec cksum {} + | LC_ALL=C sort -k3 ); }
REC_BEFORE="$(rec_state "$FR_REC")"
frozen_draw "$FR" --preview > "$CARD_OUT" 2> "$SANDBOX/card.err"; BASE_RC=$?
expect_eq "BASE-1 the preview draws, exit 0, its first line the card's title at the head" \
  "0|yes" "$BASE_RC|$(head -1 "$CARD_OUT" | gq '^Release approval · bionic 2\.9\.0 · .* · head 37a5cc9b · ' && echo yes)"
expect_eq "BASE-2 the preview leaves every file under the record folder as it was: the folder's files read (more than ten), and none written, rewritten or added" \
  "yes|" "$([ "$(printf '%s\n' "$REC_BEFORE" | gc '^\./.* [0-9]* [0-9]*$')" -gt 10 ] && echo yes)|$(diff <(printf '%s\n' "$REC_BEFORE") <(rec_state "$FR_REC") | /usr/bin/grep '^[<>]' | head -3)"
BASE_KEPT="$FR_FIXTURE/card.txt"
expect_eq "BASE-3 the card equals the kept baseline, line for line" \
  "$(cksum < "$BASE_KEPT" 2>/dev/null)" "$(cksum < "$CARD_OUT")"
cmp -s "$BASE_KEPT" "$CARD_OUT" || diff "$BASE_KEPT" "$CARD_OUT" 2>&1 | head -40
# An acting draw refuses over an unstated carried finding, and the 2.9.0 run left one.
_fr_env "$FR" bash "$BIONIC_HOOKS_DIR/session-poker.sh" finding-move record/wave-60-read-the-log/auditor-evidence-3.md#7 stated \
  'the version the close prints is the release landing'"'"'s' > /dev/null 2>&1
frozen_draw "$FR" > "$ACT_OUT" 2> "$SANDBOX/act.err"; ACT_RC=$?
# rec_named <card> -> its lines naming a record the draw writes; rec_said <card> -> its lines saying the real draw records it
rec_named() { gc -E ' — record/[^ ]*/(release-facts|calls|hand-acts)\.md$' "$1"; }
rec_said() { gc ' — recorded when the card is drawn for real$' "$1"; }
BASE_NAMED="$(rec_named "$ACT_OUT")"
expect_eq "BASE-4 the acting draw, exit 0, writes the hand acts, the counted facts and the calls in the copy and none in the fixture, its card the preview's but for the last line and the lines naming a record" \
  "0|yes yes yes|no no no|$((BASE_NAMED + 1))" \
  "$ACT_RC|$(for f in hand-acts release-facts calls; do [ -f "$FR_REC/$f.md" ] && printf 'yes ' || printf 'no '; done | sed 's/ $//')|$(for f in hand-acts release-facts calls; do [ -f "$FR_FIXTURE/bionic/docs/record/wave-60-read-the-log/$f.md" ] && printf 'yes ' || printf 'no '; done | sed 's/ $//')|$(diff "$CARD_OUT" "$ACT_OUT" | gc '^>')"
expect_eq "BASE-5 the acting draw names the records it writes (more than five lines); the preview names none of them, each of its lines saying instead it is recorded when the card is drawn for real" \
  "yes|0|$BASE_NAMED" "$([ "$BASE_NAMED" -gt 5 ] && echo yes)|$(rec_named "$CARD_OUT")|$(rec_said "$CARD_OUT")"

section "KINDS: one table of kinds; a kind that is no decision or reason is one count line and its list in the record"
# fails-when: the card prints one line per event of a kind that is no decision or reason, or a count line whose number is not
# its record's; the raw hand-holds line is drawn; the table holds a row of no known form or with no reader, or 35 rows or
# more; a fact of a kind the table lacks is drawn or not recorded; a finding two passes raised is listed twice; a finding
# with no sentence prints a line saying so; a goal its record calls met reads as holding no verdict.
CARD_SH="$BIONIC_SCRIPTS_DIR/payload/scripts/card.sh"
KINDS="$(bash "$CARD_SH" release-kinds 2>/dev/null)"
KREC="$FR_REC/release-facts.md"; KREC_NAME="record/wave-60-read-the-log/release-facts.md"
expect_eq "KIND-0 precondition: the table prints, the acting draw wrote its record, and the record holds the overrun section" "yes|yes|yes" \
  "$([ -n "$KINDS" ] && echo yes)|$([ -f "$KREC" ] && echo yes)|$(gq '^## overrun' "$KREC" 2>/dev/null && echo yes)"
# rec_entries <kind> -> the entries the record lists under the kind's section
rec_entries() { awk -v k="$1" '/^## / { f = ($2 == k) ; next } f && /^- / { print substr($0, 3) }' "$KREC" 2>/dev/null; }
expect_eq "KIND-1 AC-9.3 AC-9.4 every row names a section, a form of decision, reason, count or call, and a decision or approval that reads it; fewer than 35 rows" \
  "|yes" \
  "$(printf '%s\n' "$KINDS" | awk -F'\t' 'NF < 4 || $2 == "" || ($3 != "decision" && $3 != "reason" && $3 != "count" && $3 != "call") || $4 !~ /^(every decision|(approve|row|finding|waive):)/ { printf "%s ", $1 }')|$([ "$(printf '%s\n' "$KINDS" | gc .)" -lt 35 ] && echo yes)"
# Each count kind with entries in the record is one line on the card: its number, its noun, the record's path.
KCOUNT="$(printf '%s\n' "$KINDS" | awk -F'\t' '$3 == "count"' | while IFS=$'\t' read -r k _ _ _ noun sum _; do
  e="$(rec_entries "$k")"; [ -n "$e" ] || continue
  if [ "$sum" = - ]; then n="$(printf '%s\n' "$e" | gc .)"; else n="$(printf '%s\n' "$e" | awk '{ s += $1 } END { print s + 0 }')"; fi
  if [ "$n" = 1 ]; then w="${noun%%/*}"; else w="${noun#*/}"; fi
  printf '%s %s %s\n' "$k" "$n" "$(gc -xF -- "$n $w — $KREC_NAME" "$ACT_OUT")"
done)"
expect_eq "KIND-2 the overruns and the slow suites are counted, each on one line (the extractor reads real output)" \
  "overrun 46 1|slow-suite 2 1" \
  "$(printf '%s\n' "$KCOUNT" | /usr/bin/grep -E '^(overrun|slow-suite) ' | paste -sd'|' -)"
# The orchestrator's calls of the 2.9.0 run: fifteen rulings and eight rows it added, five born on its own call and three
# born of a finding the fix policy leaves out.
KCALLS="$FR_REC/calls.md"
expect_eq "KIND-12 AC-12.1 the calls are one line of counts by sort naming calls.md, which lists each, and the so-far line lists no row" \
  "1|15|8|0" \
  "$(gc -x "Orchestrator's calls — 15 design calls · 8 tasks added — record/wave-60-read-the-log/calls.md" "$ACT_OUT")|$(awk '/^## / { f = ($2 == "design") } f && /^- /' "$KCALLS" 2>/dev/null | gc .)|$(awk '/^## / { f = ($2 == "born") } f && /^- /' "$KCALLS" 2>/dev/null | gc .)|$(gc "own call" "$ACT_OUT")"
expect_eq "KIND-3 AC-9.1 every count kind the record lists prints exactly one line, its number the record's" "" \
  "$(printf '%s\n' "$KCOUNT" | awk 'NF && $3 != 1 { printf "%s ", $0 }')"
expect_eq "KIND-4 AC-9.1 no event of a counted kind prints its own line: no overrun, call or slow-suite line" "0|0|0" \
  "$(gc '^overrun: ' "$ACT_OUT")|$(gc '^call r' "$ACT_OUT")|$(gc '^slow ' "$ACT_OUT")"
expect_eq "KIND-5 AC-9.2 the raw hand-holds line is in the record and not on the card" "1|0" \
  "$(rec_entries handholds | gc '^hand-holds: total=')|$(gc '^hand-holds:' "$ACT_OUT")"
KU_REC="$SANDBOX/unlisted-facts.md"
KU_OUT="$(printf 'title\tP\t1\tMon\tabc12345\t1\t1\nzzz-unlisted\tan odd fact\nzzz-unlisted\ta second odd fact\n' | bash "$CARD_SH" release "$KU_REC" record/x/release-facts.md 2>&1)"; KU_RC=$?
expect_eq "KIND-6 AC-9.3 the facts of a kind the table lacks are written to the record, each of them, and not drawn (rc, the title drawn, the facts drawn, recorded)" \
  "0|1|0|2" \
  "$KU_RC|$(printf '%s\n' "$KU_OUT" | gc '^Release approval · P 1 ')|$(printf '%s\n' "$KU_OUT" | gc 'odd fact')|$(awk '/^## zzz-unlisted/ { f = 1; next } /^## / { f = 0 } f && /^- (an|a second) odd fact$/' "$KU_REC" 2>/dev/null | gc .)"
KW_FACTS="$(printf 'title\tP\t1\tMon\tabc12345\t1\t1\noverrun\truns\t7\t5\trow T4\n')"
kw_draw() {  # <record path> -> `<rc>|<count lines drawn>|<lines on stderr>` for the planted overrun drawn against that record
  local o e rc
  o="$(printf '%s\n' "$KW_FACTS" | bash "$CARD_SH" release "$1" record/x/release-facts.md 2>"$SANDBOX/kw.err")"; rc=$?
  printf '%s|%s|%s' "$rc" "$(printf '%s\n' "$o" | gc -x '1 allowance overrun — record/x/release-facts.md')" "$(gc . "$SANDBOX/kw.err")"
}
ln -s /dev/null "$SANDBOX/kw-link.md"
expect_eq "KIND-11 a record that cannot be written, a link or a missing folder, still draws its counts and says so once on stderr, as a written one draws them silently" \
  "0|1|0 0|1|1 0|1|1" "$(kw_draw "$SANDBOX/kw.md") $(kw_draw "$SANDBOX/kw-link.md") $(kw_draw "$SANDBOX/no-such-folder/kw.md")"
expect_eq "KIND-7 the table holds no row for the raw hand-holds line, and each of the four numbered decisions marks one answer its default, never the dead default none" "0|4|4|0" \
  "$(printf '%s\n' "$KINDS" | gc '^handholds	')|$(gc '^[0-9]\. ' "$ACT_OUT")|$(gc -E '^   - [a-z][a-z ,]* \((recommended, )?default\): ' "$ACT_OUT")|$(gc 'default: none' "$CARD_SH")"
# The evidence piece pass and the evidence whole pass both raise the version the close's check prints.
KD_T="the release landing changes the version the close's check prints"
expect_eq "KIND-8 AC-10.1 a finding the piece and the whole pass raised is listed once, in the record and not on the card twice" "1|0" \
  "$(gc -F -- "$KD_T" "$KREC" 2>/dev/null)|$([ "$(gc -F -- "$KD_T" "$ACT_OUT")" -gt 1 ] && echo 2 || echo 0)"
KN="$(rec_entries finding-unstated | gc .)"
expect_eq "KIND-9 AC-10.2 the findings with no sentence are counted on one line and no line says a finding states no sentence" "yes|1|0" \
  "$([ "$KN" -gt 0 ] && echo yes)|$(gc -x "$KN findings\{0,1\} with no sentence — $KREC_NAME" "$ACT_OUT")|$(gc 'states no sentence' "$ACT_OUT")"
expect_eq "KIND-10 AC-11.1 the three goals their records call met read reached: 9 of 9, and none holds no verdict" "1|0" \
  "$(gc -x 'Goals — 9 of 9 reached' "$ACT_OUT")|$(gc 'no verdict yet' "$ACT_OUT")"

# The shape of a card, from its text alone. A decision is its heading, `<n>. ` for one the reply answers or
# `- Asked of you: ` for an ask, and the indented lines under it; a section heading is a line naming one of the card's
# sections. shape_of <card file> -> `<owed> <decisions> <first decision's line> <last decision line> <lines outside
# decisions> <longest decision> <lines before the last decision that are not the title, the opening line or a decision>`;
# with `outside`, the lines outside the decisions instead.
shape_of() {
  awk -v emit="${2:-}" '
    function close_dec() { if (cur > longest) longest = cur; cur = 0 }
    NR == 2 { o = $0; owed = (match(o, /you (will )?owe [0-9]+/) ? substr(o, RSTART, RLENGTH) : (o ~ /you owe nothing/ ? "0" : "-")); sub(/.* /, "", owed) }
    /^[0-9]+\. |^- Asked of you: / { close_dec(); d++; cur = 1; last = NR; if (!first) first = NR; indec = 1; next }
    indec && /^ / { cur++; last = NR; next }
    { close_dec(); indec = 0; out++; if (NR > 2 && NF) { stray[NR] = 1 } if (emit) print }
    END { if (emit) exit; close_dec(); s = 0; for (k in stray) if (k + 0 < last) s++
          printf "%s %d %d %d %d %d %d\n", owed, d, first, last, out, longest, s }' "$1"
}
# wide_of <card file> -> `<lines outside the decisions> <past the width> <indented as no form indents>`, a fold being the last.
. "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/width.sh"
wide_of() {
  local l n=0 w=0 c=0
  while IFS= read -r l; do
    n=$((n + 1)); _bionic_cols_into "$l"; [ "$BIONIC_COLS" -le "$BIONIC_LINE_WIDTH" ] || w=$((w + 1))
    case "$l" in ' '*) printf '%s\n' "$l" | gq -E '^  (S[0-9] |[0-9]+ landings? since the whole run)' || c=$((c + 1)) ;; esac
  done <<< "$(shape_of "$1" outside)"
  printf '%d %d %d' "$n" "$w" "$c"
}
SHAPE="$(bash "$CARD_SH" release-shape 2>/dev/null)"
shape_n() { printf '%s\n' "$SHAPE" | awk -v k="$1" '$1 == k { print $2 }'; }
S_OUT="$(shape_n outside)"; S_DEC="$(shape_n decision)"; S_FIRST="$(shape_n first)"
# shape_refusals <card file> -> one word per ruled number the card breaks: opens, first, order, outside, decision
shape_refusals() {
  local owed d first last out longest stray r=""
  read -r owed d first last out longest stray <<< "$(shape_of "$1")"
  [ "$owed" = "$d" ] && sed -n 2p "$1" | gq '^This page is for your decisions' || r="$r opens"
  [ "$d" -eq 0 ] || [ "$first" -le "$S_FIRST" ] || r="$r first"
  [ "$stray" -eq 0 ] || r="$r order"
  [ "$out" -le "$S_OUT" ] || r="$r outside"
  [ "$longest" -le "$S_DEC" ] || r="$r decision"
  printf '%s' "${r# }"
}

section "OPENS: the card's second line says it is the page for the person's decisions and how many they owe"
# fails-when: the line is missing, or the count it names is not the number of decisions the card lists.
read -r SO_OWED SO_D SO_FIRST SO_LAST SO_OUT SO_LONG SO_STRAY <<< "$(shape_of "$CARD_OUT")"
expect_eq "OPEN-0 precondition: the card names the three numbers it holds to, 40 outside decisions, 6 a decision, the first decision by line 10" \
  "40|6|10" "$S_OUT|$S_DEC|$S_FIRST"
expect_eq "OPEN-1 AC-7.1 line 2 is the page for the person's decisions, and the count it names is the number of decisions drawn (the extractor read 7: 4 decisions, 3 asks)" \
  "yes|7|7" "$(sed -n 2p "$CARD_OUT" | gq '^This page is for your decisions: you owe 7' && echo yes)|$SO_OWED|$SO_D"

section "FIRST: the decisions come first, before every section"
# fails-when: Bottom line, or any line that is no decision, is drawn above the last decision.
expect_eq "FIRST-1 AC-7.2 the first decision starts at or before line 10, and nothing but the title and the opening line stands before the last decision" \
  "yes|0|yes" "$([ "$SO_FIRST" -ge 3 ] && [ "$SO_FIRST" -le "$S_FIRST" ] && echo yes)|$SO_STRAY|$(awk -v l="$SO_LAST" 'NR > l && /^Bottom line$/ { print "yes"; exit }' "$CARD_OUT")"

section "LENGTH: what is no decision fits 40 lines, and each decision 6"
# fails-when: the card over the frozen run passes 40 lines outside its decisions, or a decision of 69 words with three long answers
# passes 6 lines, is cut unmarked, or names no place in the record that holds it whole.
expect_eq "LEN-1 AC-7.3 the lines outside decisions are at most the constant, each decision at most its constant, and the card is read whole (more than 20 lines outside)" \
  "yes|yes|yes" "$([ "$SO_OUT" -le "$S_OUT" ] && echo yes)|$([ "$SO_LONG" -le "$S_DEC" ] && [ "$SO_LONG" -ge 2 ] && echo yes)|$([ "$SO_OUT" -gt 20 ] && echo yes)"
expect_eq "LEN-2 the drawn cards, the preview and the acting draw, pass every shape check" "" "$(shape_refusals "$CARD_OUT")$(shape_refusals "$ACT_OUT")"
read -r SW_N SW_WIDE SW_CONT <<< "$(wide_of "$CARD_OUT")"
expect_eq "LEN-3 no line outside the decisions passes the line's width or folds onto a second line (the extractor read every line outside)" \
  "$SO_OUT|0|0" "$SW_N|$SW_WIDE|$SW_CONT"
LW="$(printf 'w%d ' $(seq 1 34))"; LR="$SANDBOX/len/r.md"; LO="$SANDBOX/len.out"; mkdir -p "${LR%/*}"
printf "title\tP\t3.1.0\tMonday 9:00 AM\tabc12345\t3\t40\naside\t$LW${LW}ends\traise\t${LW}endr\tkeep\t${LW}endk\twaive\t${LW}endw\n" | bash "$CARD_SH" release "$LR" len/r.md 2>&1 | awk '/^- Asked of you/ { f = 1 } /^$/ { f = 0 } f' > "$LO"
len_end() { gc -E " (ends\.|endr|endk|endw)\$" "$1"; }
expect_eq "LEN-4 AC-7.3 a decision of 69 words with three long answers takes at most the constant (more than 4 lines), its sentence and each answer marked cut, its last line naming the record and a heading there that holds the last word of the sentence and of each answer" \
  "yes|4|1|4|0" "$(awk -v m="$S_DEC" 'END { if (NR <= m && NR > 4) print "yes" }' "$LO")|$(gc ' …$' "$LO")|$(gc -x "## $(sed -n '$s|.*"\(.*\)" — len/r.md$|\1|p' "$LO") — cut on the card" "$LR")|$(len_end "$LR")|$(len_end "$LO")"

section "ANY: on any run the opening line is one line, no line outside the decisions folds, and what is no decision fits 40 lines"
# fails-when: with every kind full, the opening line or a line outside the decisions folds, those lines pass 40, the lines
# left off miss the record, or a preview writes it.
ANY_DIR="$SANDBOX/any/record/wave-any"; ANY_REC="$ANY_DIR/release-facts.md"; ANY_NAME="record/wave-any/release-facts.md"
mkdir -p "$ANY_DIR"
ANY_LONG="a sentence long enough that, said whole, it passes the hundred columns of one line on the card and must be cut"
any_facts() {  # [preview] -> a run's facts, every kind the table names among them, each list longer than its line or section holds
  local i
  printf 'title\tP\t3.1.0\tMonday 9:00 AM\tabc12345\t3\t40\n'
  printf 'early\tevidence unregistered at abc12345\n'
  [ -z "${1:-}" ] || printf 'preview\n'
  printf 'criteria\t72\t0\n'
  for i in $(seq 1 30); do
    printf 'miss\tAC-%d.1\n' "$i"
    printf 'decision\trow\trow:AC-%d.1\tdefault\tAC-%d.1 (the thing it proves), not run on this release. Its test fails when: it breaks.\twaive\trun it\tAC-%d.1 is waived\tAC-%d.1 stays open\n' "$i" "$i" "$i" "$i"
  done
  for i in $(seq 1 7); do printf 'owed\tAC-4%d.1\tclose\n' "$i"; done
  for i in $(seq 1 28); do printf 'check\thooks/poker/a-file-of-the-release-check-%d.sh\n' "$i"; done
  for i in 1 2; do printf 'aside\ttests %d over its rule: nothing landed, and the person rules\traise\tname a higher rule\tkeep\tthe rule stands\n' "$i"; done
  printf 'reply\trun\n'
  for i in $(seq 1 6); do printf 'goal\toncourse\t⬜\tTheme %d — a theme whose name takes a good part of the line\t1 of 17 criteria discharged\topen: REQ-%d1, REQ-%d2, REQ-%d3 and 6 more\n' "$i" "$i" "$i" "$i"; done
  printf 'sofar\trun.so-far: 13 acts taken by hand · 0 open asks · %s\n' "$ANY_LONG"
  printf 'lateends\t3\n'
  for i in $(seq 1 12); do printf 'planrow\tT%d\tadded\n' "$i"; done
  printf 'instruction\tI%d\tkeep the card short\n' 1 2
  printf 'standing\tapprove:merge, used %d times\n' 1 2
  for i in $(seq 1 12); do printf 'call\tdesign\tr%d, row T%d\tthe choice\tthe reason\topinion not asked\n' "$i" "$i"; done
  printf 'ratio\ttest-size: 3167992/2927023 · over 240969 · %s\n' "$ANY_LONG"
  printf 'ratio\tcopies: none added since efd51c18\n'
  printf 'acceptance\t❔ acceptance — 11 of 72 criteria proved; 54 not run, 7 owed at a later step; %s\n' "$ANY_LONG"
  printf 'regression\t✖️ whole suite: none · %s\n' "$ANY_LONG"
  for i in $(seq 1 6); do printf 'before\tT%d, a planned point run whose name is long enough to pass the line with its answer\t1\tabc12345abc12345\n' "$i"; done
  for i in $(seq 1 6); do printf 'standing-red\ta-suite-%d.test.sh\tabc12345\n' "$i"; done
  for i in 1 2 3; do printf 'run\trun %d rc=1 answers=unplanned\n' "$i"; done
  for i in $(seq 1 30); do printf 'overrun\truns\t7\t5\trow T%d\n' "$i"; done
  printf 'slow-suite\ta-suite-%d.test.sh\t700\n' 1 2
  for q in evidence adversarial structure; do
    printf 'review\t✖️ %s — critic at 0950c6e4, 6 commits behind, 3 readings, 1 pass of the loop; fixes landed after the last reading, and no reviewer has read them\n' "$q"
    printf 'failed\t%s\n' "$q"
  done
  for i in 1 2 3 4; do printf 'finding\tS2\t%s (decision %d)\trecord/wave-any/critic.md#%d\t-\t-\t-\n' "$ANY_LONG" "$i" "$i"; done
  for k in fixed carried unlogged unstated; do printf 'finding-%s\tS3\ta finding %s\trecord/wave-any/critic.md#9\t-\t-\t-\n' "$k" "$k"; done
  printf 'handholds\thand-holds: total=3\n'
}
any_facts preview | bash "$CARD_SH" release "$ANY_REC" "$ANY_NAME" > "$ANY_OUT" 2> "$SANDBOX/any.err"; ANY_RC=$?
read -r AO_OWED AO_D AO_FIRST AO_LAST AO_OUT AO_LONG AO_STRAY <<< "$(shape_of "$ANY_OUT")"
expect_eq "ANY-0 precondition: the run draws, exit 0, 32 decisions read (30 decisions, 2 asks), and every section is drawn" \
  "0|32|32|7" "$ANY_RC|$AO_OWED|$AO_D|$(gc -E '^(Bottom line|Goals — 0 of 6 reached|Orchestrator.s calls — |Tests|Reviews|Findings — [0-9]+|Preview only: )' "$ANY_OUT")"
expect_eq "ANY-1 AC-7.2 the opening line is one line: the first decision is line 3, and nothing but the title and the opening line stands before the last decision" \
  "3|0" "$AO_FIRST|$AO_STRAY"
expect_eq "ANY-2 AC-7.3 what is no decision takes at most the constant, the card is read whole (more than 20 lines outside and a decision of more than one line), and the preview passes every shape check" \
  "yes|yes|yes|" "$([ "$AO_OUT" -le "$S_OUT" ] && echo yes)|$([ "$AO_OUT" -gt 20 ] && echo yes)|$([ "$AO_LONG" -ge 2 ] && echo yes)|$(shape_refusals "$ANY_OUT")"
read -r AW_N AW_WIDE AW_CONT <<< "$(wide_of "$ANY_OUT")"
expect_eq "ANY-3 no line outside the decisions passes the width or folds onto a second line (the extractor read every line outside)" \
  "$AO_OUT|0|0" "$AW_N|$AW_WIDE|$AW_CONT"
expect_eq "ANY-4 the preview writes no record and no list of calls, and says it records nothing" "no|no|1" \
  "$([ -e "$ANY_REC" ] && echo yes || echo no)|$([ -e "$ANY_DIR/calls.md" ] && echo yes || echo no)|$(gc '^Preview only: nothing is recorded' "$ANY_OUT")"
any_facts | bash "$CARD_SH" release "$ANY_REC" "$ANY_NAME" > "$AA_OUT" 2>/dev/null
ANY_FOLDS="$(/usr/bin/grep -E "^and [0-9]+ more — $ANY_NAME\$" "$AA_OUT" | awk '{ s += $2 } END { print s + 0 }')"
ANY_LISTED="$(awk '/^## / { f = (index($0, " left off the card") > 0); next } f && /^- / { n++ } END { print n + 0 }' "$ANY_REC" 2>/dev/null)"
expect_eq "ANY-5 drawn to act, the record is written, the card holds the lines it left off as counts naming it, and the record lists each of them, and the card passes every shape check" \
  "yes|yes|$ANY_FOLDS|" "$([ -f "$ANY_REC" ] && echo yes)|$([ "$ANY_FOLDS" -gt 0 ] && echo yes)|$ANY_LISTED|$(shape_refusals "$AA_OUT")"
ANY_NAMED="$(gc -E " — record/wave-any/(release-facts|calls)\.md\$" "$AA_OUT")"
expect_eq "ANY-6 the preview names neither record, its count, calls and \`and <n> more\` lines saying each is recorded when the card is drawn for real, as many as the acting draw names" \
  "calls count fold|0|$ANY_NAMED" \
  "$(awk '/ — record\/wave-any\// { k = /^and [0-9]+ more / ? "fold" : /^Orchestrator/ ? "calls" : "count"; if (!(k in s)) { s[k]; o = o (o == "" ? "" : " ") k } } END { print o }' "$AA_OUT" | tr ' ' '\n' | LC_ALL=C sort | paste -sd' ' -)|$(gc -E 'record/wave-any/(release-facts|calls)\.md' "$ANY_OUT")|$(rec_said "$ANY_OUT")"

section "MUTANTS: a card a line too long, and one with its decisions moved last, are each refused"
# fails-when: the length check compares against a number larger than the constant; the order check lets a decision
# stand below a section; the decision check lets a decision pass the constant.
M_LONG="$SANDBOX/card-long.txt"; M_LAST="$SANDBOX/card-last.txt"; M_DEC="$SANDBOX/card-dec.txt"
awk -v n="$(( S_OUT - SO_OUT + 1 ))" '{ print } /^Tests$/ { for (i = 1; i <= n; i++) print "planted line " i }' "$CARD_OUT" > "$M_LONG"
awk -v f="$SO_FIRST" -v l="$SO_LAST" 'NR >= f && NR <= l { d = d $0 "\n"; next } { print } END { printf "%s", d }' "$CARD_OUT" > "$M_LAST"
awk -v f="$SO_FIRST" -v m="$S_DEC" 'NR == f { print; for (i = 1; i < m + 1; i++) print "  planted line " i; skip = 1; next } skip && /^ / { next } { skip = 0; print }' "$CARD_OUT" > "$M_DEC"
expect_eq "MUT-0 precondition: the long copy holds one line past the constant outside decisions, the moved copy the same decisions, last, the lengthened copy one decision of one line past the constant and the same count" \
  "$(( S_OUT + 1 ))|$SO_D|yes|$(( S_DEC + 1 ))|$SO_D" \
  "$(shape_of "$M_LONG" | awk '{ print $5 }')|$(shape_of "$M_LAST" | awk '{ print $2 }')|$([ "$(shape_of "$M_LAST" | awk '{ print $3 }')" -gt "$SO_LAST" ] && echo yes)|$(shape_of "$M_DEC" | awk '{ print $6 }')|$(shape_of "$M_DEC" | awk '{ print $2 }')"
expect_eq "MUT-1 AC-7.4 the card one line too long is refused by the length check alone" "outside" "$(shape_refusals "$M_LONG")"
expect_eq "MUT-2 AC-7.4 the card with its decisions moved last is refused by the order checks" "first order" "$(shape_refusals "$M_LAST")"
expect_eq "MUT-3 AC-7.4 the card with one decision of seven lines is refused, naming the decision, by the decision check alone" "decision" "$(shape_refusals "$M_DEC")"

section "CELL: a Criterion cell holds criterion ids joined by commas; the design's parse refuses any other words, naming the cell"
# fails-when: the design's parse reads a spec whose Criterion cell holds words that are no criterion, so the cell is skipped
# or read as one name later; it refuses a cell naming two criteria; the release card's decision for a criterion of a
# shared cell leaves out that row's approach, or names the pair as one criterion.
FR_SPEC="$FR/bionic/.bionic/docs/specs/epic-23-bionic-tech-debt/wave-60-read-the-log.spec.md"
# cell_card <cell> -> the Step 2 parse over a copy of the frozen spec with one Criterion cell reading <cell>: `rc=<exit>`
# and its refusal. The frozen spec's Test cells name no section, so the copy's each name a new one, as the put asks.
cell_card() {
  local c="$SANDBOX/cell.spec.md"
  awk -F'|' -v OFS='|' -v cell="$1" 'index($0, "| REQ-") == 1 && NF >= 8 { $6 = " `tests/run.sh --only x.test.sh` new § CELL → it holds " }
    { if (index($0, "| REQ-12 |") == 1) sub(/[|] AC-12[.]1 [|]/, "| " cell " |"); print }' "$FR_SPEC" > "$c"
  bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && { plan_read_doc step2 "$2" || { printf "%s\n" "$PLAN_DOC_ERR" >&2; exit 1; }; }' _ \
    "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$c" > /dev/null 2> "$SANDBOX/cell.err"; printf 'rc=%s\n' "$?"; cat "$SANDBOX/cell.err"
}
expect_eq "CELL-0 precondition: the frozen spec holds the AC-12.1 row, and its copy is read as written, exit 0" "1|rc=0" \
  "$(gc '^| REQ-12 | [^|]* | AC-12\.1 |' "$FR_SPEC")|$(cell_card 'AC-12.1')"
expect_eq "CELL-1 AC-11.2 a cell naming two criteria, with or without a blank after the comma, is read" "rc=0|rc=0" \
  "$(cell_card 'AC-12.1, AC-33.3')|$(cell_card 'AC-12.1,AC-33.3')"
for CELL_WORDS in 'see AC-12.1 and AC-33.3' 'AC-12.1 the card over wave 58' 'AC-12.1,'; do
  CELL_OUT="$(cell_card "$CELL_WORDS")"
  expect_eq "CELL-2 AC-11.2 a cell reading '$CELL_WORDS' is refused at the design's parse, naming its row and the cell" "rc=1|1" \
    "$(printf '%s\n' "$CELL_OUT" | head -1)|$(printf '%s\n' "$CELL_OUT" | gc -F "REQ-12: the Criterion cell '$CELL_WORDS'")"
done
# The release card over the frozen run with one criterion moved into another's cell: each is its own decision, and
# each sentence names the shared row's approach.
CELL_APPROACH="2.8.0's card over wave 58's run, and each fixed line driven"
cell_decisions() { gc -E "^[0-9]+\. AC-(12\.1|33\.3) \($CELL_APPROACH\)" "$1"; }
expect_eq "CELL-3 precondition: the kept card holds AC-12.1's decision with its row's approach, and AC-33.3's with its own" "1|1" \
  "$(cell_decisions "$CARD_OUT")|$(gc -E '^[0-9]+\. AC-33\.3 \(the numbers record read as text' "$CARD_OUT")"
awk '{ if (index($0, "| REQ-33 |") == 1 && index($0, "| AC-33.3 |")) next
       if (index($0, "| REQ-12 |") == 1) sub(/[|] AC-12[.]1 [|]/, "| AC-12.1, AC-33.3 |"); print }' "$FR_SPEC" > "$SANDBOX/shared.spec.md" \
  && cp "$SANDBOX/shared.spec.md" "$FR_SPEC"
frozen_draw "$FR" --preview > "$SANDBOX/cell-card.out" 2> "$SANDBOX/cell-card.err"; CELL_RC=$?
expect_eq "CELL-4 the frozen spec now holds the two criteria in one cell and no AC-33.3 row of its own, and the card draws, exit 0" "1|0|0" \
  "$(gc -F '| AC-12.1, AC-33.3 |' "$FR_SPEC")|$(gc -F '| AC-33.3 |' "$FR_SPEC")|$CELL_RC"
expect_eq "CELL-5 AC-11.1 each criterion of the shared cell is its own decision, its sentence naming the shared row's approach" "2" \
  "$(cell_decisions "$SANDBOX/cell-card.out")"

finish
