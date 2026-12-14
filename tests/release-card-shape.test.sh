#!/bin/bash
# tests/release-card-shape.test.sh — the release approval card drawn over a real run: the 2.9.0 run, frozen at the instant
# its card was drawn (tests/lib/frozen-run.sh, tests/fixtures/run-2.9.0).
#
#   §BASELINE  the card the code draws over the frozen run equals the kept text, card.txt beside the fixture; a preview
#              leaves the record folder as it was, and the acting draw writes its records in the copy, never the fixture;
#              a line naming a record the draw writes names its path on the acting draw, and on a preview says instead
#              it is recorded when the card is drawn for real.
#   §KINDS     card.sh's one table of kinds names each kind's section, form and reader, in fewer than 35 rows; a counted
#              kind is one line, its number the record's, and its list in record/<wave>/release-facts.md; a kind the
#              table lacks is recorded and not drawn, the raw hand-holds line among them; a finding two passes raised
#              is listed once; a finding with no sentence is counted; a goal its record calls met reads reached.
#   §OPENS     the second line says the page is for the person's decisions and counts the decisions drawn.
#   §FIRST     the decisions come first, before every section, the first by line 10.
#   §LENGTH    what is no decision fits 40 lines, the number card.sh release-shape prints; no line outside the
#              decisions passes the width or folds; a decision is drawn whole, its last word and each answer's last.
#   §ANY       over a run the suite makes with every kind full, the opening line is one line, no line outside the
#              decisions folds, those lines fit 40, and each `and <n> more` counts the lines the record lists for it.
#   §MUTANTS   the shape checks refuse a card a line too long and a card with its decisions moved last.
#
# FIXTURE FIDELITY: measured, not synthesized. The fixture is the 2.9.0 run's own log cut at 2026-12-12T18:19:23Z, its plan, its
# specs and the eighteen record files the card reads (the evidence the log's proofs cite and the three goal records); with
# the whole record folder in their place the card drawn is the same. The 2.8.0 code drawn over the same copy gives the card
# the person approved, but for the lines that read the plan's approved text, which was not kept: the plan as it stands is
# taken as approved, so the card says the plan is unchanged since its approval.
# ANTI-VACUITY: BASE-1 proves the draw printed a card with the run's title before BASE-3 compares it; BASE-2 reads more than ten files
# before it finds none changed, and BASE-4's absence in the fixture sits beside the same files' presence in the copy. KIND-0 proves the table and the record are read before any
# case reads them; KIND-2's three counted kinds, read through the same extractor, stand beside KIND-3's empty answer and
# KIND-4's absent lines; KIND-5, KIND-8 and KIND-9 each pair an absence on the card with a presence in the record.
# OPEN-0 proves the two numbers are read before any shape case compares against them; OPEN-1 proves the extractor finds
# the six decisions of the real card, and LEN-1 that it read the card whole; MUT-0 proves each altered copy holds what its
# case says before MUT-1 and MUT-2 read their refusals, and LEN-2 shows the same checks pass the card drawn.
# ANY-0 proves the made run draws every decision and section before ANY-1 to ANY-5 read it; ANY-2 reads more than 20
# lines outside, and ANY-5 pairs each count line with the record's entries under its section.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/frozen-run.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/release-card-shape.XXXXXX")" && pwd -P)"
trap 'rm -rf "$SANDBOX"' EXIT
FR="$SANDBOX/frozen"; mkdir -p "$FR"
FR_REC="$FR/bionic/.bionic/docs/record/wave-60-read-the-log"
frozen_run "$FR" || { echo "release-card-shape: the frozen run was not built" >&2; exit 1; }

section "BASELINE: the card drawn over the frozen 2.9.0 run equals the kept text; a preview writes nothing, the acting draw its records"
# fails-when: the copy stands anywhere but the card's head, or keeps a remote a draw could reach; the card's code draws other
# text over the same run, so a change to the card's shape lands unseen; the preview writes a record; the acting draw none.
expect_eq "BASE-0 precondition: the copy's working branch is at the card's head, main at the run's base, and no remote" \
  "$FR_HEAD|$FR_BASE|0" \
  "$(git -C "$FR/bionic" rev-parse HEAD)|$(git -C "$FR/bionic" rev-parse main)|$(git -C "$FR/bionic" remote | /usr/bin/grep -c .)"
# rec_state <folder> -> per file: its path, times and checksum
rec_state() { ( cd "$1" 2>/dev/null && find . -type f -exec stat -f '%N %m %c' {} + | LC_ALL=C sort && find . -type f -exec cksum {} + | LC_ALL=C sort -k3 ); }
REC_BEFORE="$(rec_state "$FR_REC")"
frozen_draw "$FR" --preview > "$SANDBOX/card.out" 2> "$SANDBOX/card.err"; BASE_RC=$?
expect_eq "BASE-1 the preview draws, exit 0, its first line the card's title at the head" \
  "0|yes" "$BASE_RC|$(head -1 "$SANDBOX/card.out" | /usr/bin/grep -q '^Release approval · bionic 2\.9\.0 · .* · head 37a5cc9b · ' && echo yes)"
expect_eq "BASE-2 the preview leaves every file under the record folder as it was: the folder's files read (more than ten), and none written, rewritten or added" \
  "yes|" "$([ "$(printf '%s\n' "$REC_BEFORE" | /usr/bin/grep -c '^\./.* [0-9]* [0-9]*$')" -gt 10 ] && echo yes)|$(diff <(printf '%s\n' "$REC_BEFORE") <(rec_state "$FR_REC") | /usr/bin/grep '^[<>]' | head -3)"
BASE_KEPT="$FR_FIXTURE/card.txt"
expect_eq "BASE-3 the card equals the kept baseline, line for line" \
  "$(cksum < "$BASE_KEPT" 2>/dev/null)" "$(cksum < "$SANDBOX/card.out")"
cmp -s "$BASE_KEPT" "$SANDBOX/card.out" || diff "$BASE_KEPT" "$SANDBOX/card.out" 2>&1 | head -40
# An acting draw refuses over an unstated carried finding, and the 2.9.0 run left one.
_fr_env "$FR" bash "$BIONIC_HOOKS_DIR/session-poker.sh" finding-move record/wave-60-read-the-log/auditor-evidence-3.md#7 stated \
  'the version the close prints is the release landing'"'"'s' > /dev/null 2>&1
frozen_draw "$FR" > "$SANDBOX/act.out" 2> "$SANDBOX/act.err"; ACT_RC=$?
# rec_named <card> -> its lines naming a record the draw writes; rec_said <card> -> its lines saying the real draw records it
rec_named() { /usr/bin/grep -cE ' — record/[^ ]*/(release-facts|calls|hand-acts)\.md$' "$1"; }
rec_said() { /usr/bin/grep -c ' — recorded when the card is drawn for real$' "$1"; }
BASE_NAMED="$(rec_named "$SANDBOX/act.out")"
expect_eq "BASE-4 the acting draw, exit 0, writes the hand acts, the counted facts and the calls in the copy and none in the fixture, its card the preview's but for the last line and the lines naming a record" \
  "0|yes yes yes|no no no|$((BASE_NAMED + 1))" \
  "$ACT_RC|$(for f in hand-acts release-facts calls; do [ -f "$FR_REC/$f.md" ] && printf 'yes ' || printf 'no '; done | sed 's/ $//')|$(for f in hand-acts release-facts calls; do [ -f "$FR_FIXTURE/bionic/docs/record/wave-60-read-the-log/$f.md" ] && printf 'yes ' || printf 'no '; done | sed 's/ $//')|$(diff "$SANDBOX/card.out" "$SANDBOX/act.out" | /usr/bin/grep -c '^>')"
expect_eq "BASE-5 the acting draw names the records it writes (more than five lines); the preview names none of them, each of its lines saying instead it is recorded when the card is drawn for real" \
  "yes|0|$BASE_NAMED" "$([ "$BASE_NAMED" -gt 5 ] && echo yes)|$(rec_named "$SANDBOX/card.out")|$(rec_said "$SANDBOX/card.out")"

section "KINDS: one table of kinds; a kind that is no decision or reason is one count line and its list in the record"
# fails-when: the card prints one line per event of a kind that is no decision or reason, or a count line whose number is not
# its record's; the raw hand-holds line is drawn; the table holds a row of no known form or with no reader, or 35 rows or
# more; a fact of a kind the table lacks is drawn or not recorded; a finding two passes raised is listed twice; a finding
# with no sentence prints a line saying so; a goal its record calls met reads as holding no verdict.
CARD_SH="$BIONIC_SCRIPTS_DIR/payload/scripts/card.sh"
KINDS="$(bash "$CARD_SH" release-kinds 2>/dev/null)"
KREC="$FR_REC/release-facts.md"; KREC_NAME="record/wave-60-read-the-log/release-facts.md"
expect_eq "KIND-0 precondition: the table prints, the acting draw wrote its record, and the record holds the overrun section" "yes|yes|yes" \
  "$([ -n "$KINDS" ] && echo yes)|$([ -f "$KREC" ] && echo yes)|$(/usr/bin/grep -q '^## overrun' "$KREC" 2>/dev/null && echo yes)"
# rec_entries <kind> -> the entries the record lists under the kind's section
rec_entries() { awk -v k="$1" '/^## / { f = ($2 == k) ; next } f && /^- / { print substr($0, 3) }' "$KREC" 2>/dev/null; }
expect_eq "KIND-1 AC-9.3 AC-9.4 every row names a section, a form of decision, reason, count or call, and a decision or approval that reads it; fewer than 35 rows" \
  "|yes" \
  "$(printf '%s\n' "$KINDS" | awk -F'\t' 'NF < 4 || $2 == "" || ($3 != "decision" && $3 != "reason" && $3 != "count" && $3 != "call") || $4 !~ /^(every decision|(approve|row|finding|waive):)/ { printf "%s ", $1 }')|$([ "$(printf '%s\n' "$KINDS" | /usr/bin/grep -c .)" -lt 35 ] && echo yes)"
# Each count kind with entries in the record is one line on the card: its number, its noun, the record's path.
KCOUNT="$(printf '%s\n' "$KINDS" | awk -F'\t' '$3 == "count"' | while IFS=$'\t' read -r k _ _ _ noun sum _; do
  e="$(rec_entries "$k")"; [ -n "$e" ] || continue
  if [ "$sum" = - ]; then n="$(printf '%s\n' "$e" | /usr/bin/grep -c .)"; else n="$(printf '%s\n' "$e" | awk '{ s += $1 } END { print s + 0 }')"; fi
  if [ "$n" = 1 ]; then w="${noun%%/*}"; else w="${noun#*/}"; fi
  printf '%s %s %s\n' "$k" "$n" "$(/usr/bin/grep -cxF -- "$n $w — $KREC_NAME" "$SANDBOX/act.out")"
done)"
expect_eq "KIND-2 the overruns and the slow suites are counted, each on one line (the extractor reads real output)" \
  "overrun 46 1|slow-suite 2 1" \
  "$(printf '%s\n' "$KCOUNT" | /usr/bin/grep -E '^(overrun|slow-suite) ' | paste -sd'|' -)"
# The orchestrator's calls of the 2.9.0 run: fifteen rulings and eight rows it added, five born on its own call and three
# born of a finding the fix policy leaves out.
KCALLS="$FR_REC/calls.md"
expect_eq "KIND-12 AC-12.1 the calls are one line of counts by sort naming calls.md, which lists each, and the so-far line lists no row" \
  "1|15|8|0" \
  "$(/usr/bin/grep -cx "Orchestrator's calls — 15 design calls · 8 tasks added — record/wave-60-read-the-log/calls.md" "$SANDBOX/act.out")|$(awk '/^## / { f = ($2 == "design") } f && /^- /' "$KCALLS" 2>/dev/null | /usr/bin/grep -c .)|$(awk '/^## / { f = ($2 == "born") } f && /^- /' "$KCALLS" 2>/dev/null | /usr/bin/grep -c .)|$(/usr/bin/grep -c "own call" "$SANDBOX/act.out")"
expect_eq "KIND-3 AC-9.1 every count kind the record lists prints exactly one line, its number the record's" "" \
  "$(printf '%s\n' "$KCOUNT" | awk 'NF && $3 != 1 { printf "%s ", $0 }')"
expect_eq "KIND-4 AC-9.1 no event of a counted kind prints its own line: no overrun, call or slow-suite line" "0|0|0" \
  "$(/usr/bin/grep -c '^overrun: ' "$SANDBOX/act.out")|$(/usr/bin/grep -c '^call r' "$SANDBOX/act.out")|$(/usr/bin/grep -c '^slow ' "$SANDBOX/act.out")"
expect_eq "KIND-5 AC-9.2 the raw hand-holds line is in the record and not on the card" "1|0" \
  "$(rec_entries handholds | /usr/bin/grep -c '^hand-holds: total=')|$(/usr/bin/grep -c '^hand-holds:' "$SANDBOX/act.out")"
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
expect_eq "KIND-7 the table holds no row for the raw hand-holds line, and each of the three numbered decisions marks one answer its default, never the dead default none" "0|3|3|0" \
  "$(printf '%s\n' "$KINDS" | /usr/bin/grep -c '^handholds	')|$(/usr/bin/grep -c '^[0-9]\. ' "$SANDBOX/act.out")|$(/usr/bin/grep -cE '^   - [a-z][a-z ,]* \((recommended, )?default\): ' "$SANDBOX/act.out")|$(/usr/bin/grep -c 'default: none' "$CARD_SH")"
# The evidence piece pass and the evidence whole pass both raise the version the close's check prints.
KD_T="the release landing changes the version the close's check prints"
expect_eq "KIND-8 AC-10.1 a finding the piece and the whole pass raised is listed once, in the record and not on the card twice" "1|0" \
  "$(/usr/bin/grep -cF -- "$KD_T" "$KREC" 2>/dev/null)|$([ "$(/usr/bin/grep -cF -- "$KD_T" "$SANDBOX/act.out")" -gt 1 ] && echo 2 || echo 0)"
KN="$(rec_entries finding-unstated | /usr/bin/grep -c .)"
expect_eq "KIND-9 AC-10.2 the findings with no sentence are counted on one line and no line says a finding states no sentence" "yes|1|0" \
  "$([ "$KN" -gt 0 ] && echo yes)|$(/usr/bin/grep -cx "$KN findings\{0,1\} with no sentence — $KREC_NAME" "$SANDBOX/act.out")|$(/usr/bin/grep -c 'states no sentence' "$SANDBOX/act.out")"
expect_eq "KIND-10 AC-11.1 the three goals their records call met read reached: 9 of 9, and none holds no verdict" "1|0" \
  "$(/usr/bin/grep -cx 'Goals — 9 of 9 reached' "$SANDBOX/act.out")|$(/usr/bin/grep -c 'no verdict yet' "$SANDBOX/act.out")"

# The shape of a card, from its text alone. A decision is its heading, `<n>. ` for one the reply answers or
# `- Not by reply: ` for an ask, and the indented lines under it; a section heading is a line naming one of the card's
# sections. shape_of <card file> -> `<owed> <decisions> <first decision's line> <last decision line> <lines outside
# decisions> <lines before the last decision that are not the title, the opening line or a decision>`;
# with `outside`, the lines outside the decisions instead.
shape_of() {
  awk -v emit="${2:-}" '
    NR == 2 { o = $0; owed = (match(o, /you (will )?owe [0-9]+/) ? substr(o, RSTART, RLENGTH) : (o ~ /you owe nothing/ ? "0" : "-")); sub(/.* /, "", owed) }
    /^[0-9]+\. |^- Not by reply: / { d++; last = NR; if (!first) first = NR; indec = 1; next }
    indec && /^ / { last = NR; next }
    { indec = 0; out++; if (NR > 2 && NF) { stray[NR] = 1 } if (emit) print }
    END { if (emit) exit; s = 0; for (k in stray) if (k + 0 < last) s++
          printf "%s %d %d %d %d %d\n", owed, d, first, last, out, s }' "$1"
}
# wide_of <card file> -> `<lines outside the decisions> <past the width> <indented as no form indents>`, a fold being the last.
. "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/width.sh"
wide_of() {
  local l n=0 w=0 c=0
  while IFS= read -r l; do
    n=$((n + 1)); _bionic_cols_into "$l"; [ "$BIONIC_COLS" -le "$BIONIC_LINE_WIDTH" ] || w=$((w + 1))
    case "$l" in ' '*) printf '%s\n' "$l" | /usr/bin/grep -qE '^  (S[0-9] |[0-9]+ landings? since the whole run)' || c=$((c + 1)) ;; esac
  done <<< "$(shape_of "$1" outside)"
  printf '%d %d %d' "$n" "$w" "$c"
}
SHAPE="$(bash "$CARD_SH" release-shape 2>/dev/null)"
shape_n() { printf '%s\n' "$SHAPE" | awk -v k="$1" '$1 == k { print $2 }'; }
S_OUT="$(shape_n outside)"; S_FIRST="$(shape_n first)"
# shape_refusals <card file> -> one word per ruled number the card breaks: opens, first, order, outside
shape_refusals() {
  local owed d first last out stray r=""
  read -r owed d first last out stray <<< "$(shape_of "$1")"
  [ "$owed" = "$d" ] && sed -n 2p "$1" | /usr/bin/grep -q '^This page is for your decisions' || r="$r opens"
  [ "$d" -eq 0 ] || [ "$first" -le "$S_FIRST" ] || r="$r first"
  [ "$stray" -eq 0 ] || r="$r order"
  [ "$out" -le "$S_OUT" ] || r="$r outside"
  printf '%s' "${r# }"
}

section "OPENS: the card's second line says it is the page for the person's decisions and how many they owe"
# fails-when: the line is missing, or the count it names is not the number of decisions the card lists.
read -r SO_OWED SO_D SO_FIRST SO_LAST SO_OUT SO_STRAY <<< "$(shape_of "$SANDBOX/card.out")"
expect_eq "OPEN-0 precondition: the card names the two numbers it holds to, 40 outside decisions, the first decision by line 10" \
  "40|10" "$S_OUT|$S_FIRST"
expect_eq "OPEN-1 AC-7.1 line 2 is the page for the person's decisions, and the count it names is the number of decisions drawn (the extractor read 6: 3 by reply, 3 asks)" \
  "yes|6|6" "$(sed -n 2p "$SANDBOX/card.out" | /usr/bin/grep -q '^This page is for your decisions: you owe 6' && echo yes)|$SO_OWED|$SO_D"

section "FIRST: the decisions come first, before every section"
# fails-when: Bottom line, or any line that is no decision, is drawn above the last decision.
expect_eq "FIRST-1 AC-7.2 the first decision starts at or before line 10, and nothing but the title and the opening line stands before the last decision" \
  "yes|0|yes" "$([ "$SO_FIRST" -ge 3 ] && [ "$SO_FIRST" -le "$S_FIRST" ] && echo yes)|$SO_STRAY|$(awk -v l="$SO_LAST" 'NR > l && /^Bottom line$/ { print "yes"; exit }' "$SANDBOX/card.out")"

section "LENGTH: what is no decision fits 40 lines, and a decision is drawn whole"
# fails-when: the card over the frozen run passes 40 lines outside its decisions, or a decision of 35 words with three long answers
# loses the end of its sentence or of an answer.
expect_eq "LEN-1 AC-7.3 the lines outside decisions are at most the constant, and the card is read whole (more than 20 lines outside)" \
  "yes|yes" "$([ "$SO_OUT" -le "$S_OUT" ] && echo yes)|$([ "$SO_OUT" -gt 20 ] && echo yes)"
expect_eq "LEN-2 the drawn card passes every shape check" "" "$(shape_refusals "$SANDBOX/card.out")"
read -r SW_N SW_WIDE SW_CONT <<< "$(wide_of "$SANDBOX/card.out")"
expect_eq "LEN-3 no line outside the decisions passes the line's width or folds onto a second line (the extractor read every line outside)" \
  "$SO_OUT|0|0" "$SW_N|$SW_WIDE|$SW_CONT"
LEN_W="$(printf 'w%d ' $(seq 1 34))"
LEN_OUT="$(printf 'title\tP\t3.1.0\tMonday 9:00 AM\tabc12345\t3\t40\npreview\naside\t%sends\traise\t%sendr\tkeep\t%sendk\twaive\t%sendw\n' "$LEN_W" "$LEN_W" "$LEN_W" "$LEN_W" | bash "$CARD_SH" release "$SANDBOX/len/release-facts.md" record/len/release-facts.md 2>&1)"
len_end() { printf '%s\n' "$LEN_OUT" | /usr/bin/grep -cE " $1\$"; }
expect_eq "LEN-4 a decision of 35 words with three long answers is drawn whole: more than 6 lines, and the last word of its sentence and of each answer is on the card" \
  "yes|1|1|1|1" "$(printf '%s\n' "$LEN_OUT" | awk '/^- Not by reply/ { f = 1 } /^$/ { f = 0 } f { n++ } END { print (n > 6 ? "yes" : "no") }')|$(len_end 'ends\.')|$(len_end endr)|$(len_end endk)|$(len_end endw)"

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
  for q in evidence adversarial structure; do printf 'review\t➖ %s — critic at 0950c6e4, 6 commits behind, result fail, covered\tT39 at 3a664ef2\tT40 at 693bffe8\n' "$q"; done
  for i in 1 2 3 4; do printf 'finding\tS2\t%s (decision %d)\trecord/wave-any/critic.md#%d\t-\t-\t-\n' "$ANY_LONG" "$i" "$i"; done
  for k in fixed carried unlogged unstated; do printf 'finding-%s\tS3\ta finding %s\trecord/wave-any/critic.md#9\t-\t-\t-\n' "$k" "$k"; done
  printf 'handholds\thand-holds: total=3\n'
}
any_facts preview | bash "$CARD_SH" release "$ANY_REC" "$ANY_NAME" > "$SANDBOX/any.out" 2> "$SANDBOX/any.err"; ANY_RC=$?
read -r AO_OWED AO_D AO_FIRST AO_LAST AO_OUT AO_STRAY <<< "$(shape_of "$SANDBOX/any.out")"
expect_eq "ANY-0 precondition: the run draws, exit 0, 32 decisions read (30 by reply, 2 asks), and every section is drawn" \
  "0|32|32|7" "$ANY_RC|$AO_OWED|$AO_D|$(/usr/bin/grep -cE '^(Bottom line|Goals — 0 of 6 reached|Orchestrator.s calls — |Tests|Reviews|Findings — [0-9]+|Preview only: )' "$SANDBOX/any.out")"
expect_eq "ANY-1 AC-7.2 the opening line is one line: the first decision is line 3, and nothing but the title and the opening line stands before the last decision" \
  "3|0" "$AO_FIRST|$AO_STRAY"
expect_eq "ANY-2 AC-7.3 what is no decision takes at most the constant, and the card is read whole (more than 20 lines outside)" \
  "yes|yes" "$([ "$AO_OUT" -le "$S_OUT" ] && echo yes)|$([ "$AO_OUT" -gt 20 ] && echo yes)"
read -r AW_N AW_WIDE AW_CONT <<< "$(wide_of "$SANDBOX/any.out")"
expect_eq "ANY-3 no line outside the decisions passes the width or folds onto a second line (the extractor read every line outside)" \
  "$AO_OUT|0|0" "$AW_N|$AW_WIDE|$AW_CONT"
expect_eq "ANY-4 the preview writes no record and no list of calls, and says it records nothing" "no|no|1" \
  "$([ -e "$ANY_REC" ] && echo yes || echo no)|$([ -e "$ANY_DIR/calls.md" ] && echo yes || echo no)|$(/usr/bin/grep -c '^Preview only: nothing is recorded' "$SANDBOX/any.out")"
any_facts | bash "$CARD_SH" release "$ANY_REC" "$ANY_NAME" > "$SANDBOX/any-act.out" 2>/dev/null
ANY_FOLDS="$(/usr/bin/grep -E "^and [0-9]+ more — $ANY_NAME\$" "$SANDBOX/any-act.out" | awk '{ s += $2 } END { print s + 0 }')"
ANY_LISTED="$(awk '/^## / { f = (index($0, " left off the card") > 0); next } f && /^- / { n++ } END { print n + 0 }' "$ANY_REC" 2>/dev/null)"
expect_eq "ANY-5 drawn to act, the record is written, the card holds the lines it left off as counts naming it, and the record lists each of them" \
  "yes|yes|$ANY_FOLDS" "$([ -f "$ANY_REC" ] && echo yes)|$([ "$ANY_FOLDS" -gt 0 ] && echo yes)|$ANY_LISTED"
ANY_NAMED="$(/usr/bin/grep -cE " — record/wave-any/(release-facts|calls)\.md\$" "$SANDBOX/any-act.out")"
expect_eq "ANY-6 the preview names neither record, its count, calls and \`and <n> more\` lines saying each is recorded when the card is drawn for real, as many as the acting draw names" \
  "calls count fold|0|$ANY_NAMED" \
  "$(awk '/ — record\/wave-any\// { k = /^and [0-9]+ more / ? "fold" : /^Orchestrator/ ? "calls" : "count"; if (!(k in s)) { s[k]; o = o (o == "" ? "" : " ") k } } END { print o }' "$SANDBOX/any-act.out" | tr ' ' '\n' | LC_ALL=C sort | paste -sd' ' -)|$(/usr/bin/grep -cE 'record/wave-any/(release-facts|calls)\.md' "$SANDBOX/any.out")|$(rec_said "$SANDBOX/any.out")"

section "MUTANTS: a card a line too long, and one with its decisions moved last, are each refused"
# fails-when: the length check compares against a number larger than the constant; the order check lets a decision
# stand below a section.
M_LONG="$SANDBOX/card-long.txt"; M_LAST="$SANDBOX/card-last.txt"
awk -v n="$(( S_OUT - SO_OUT + 1 ))" '{ print } /^Tests$/ { for (i = 1; i <= n; i++) print "planted line " i }' "$SANDBOX/card.out" > "$M_LONG"
awk -v f="$SO_FIRST" -v l="$SO_LAST" 'NR >= f && NR <= l { d = d $0 "\n"; next } { print } END { printf "%s", d }' "$SANDBOX/card.out" > "$M_LAST"
expect_eq "MUT-0 precondition: the long copy holds one line past the constant outside decisions, the moved copy the same decisions, last" \
  "$(( S_OUT + 1 ))|$SO_D|yes" \
  "$(shape_of "$M_LONG" | awk '{ print $5 }')|$(shape_of "$M_LAST" | awk '{ print $2 }')|$([ "$(shape_of "$M_LAST" | awk '{ print $3 }')" -gt "$SO_LAST" ] && echo yes)"
expect_eq "MUT-1 AC-7.4 the card one line too long is refused by the length check alone" "outside" "$(shape_refusals "$M_LONG")"
expect_eq "MUT-2 AC-7.4 the card with its decisions moved last is refused by the order checks" "first order" "$(shape_refusals "$M_LAST")"

finish
