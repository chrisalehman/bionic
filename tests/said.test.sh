#!/bin/bash
# `said_fold` (payload/scripts/lib/said.sh): its bytes on hard texts, its time on a changelog's size.
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/said.sh" || exit 1
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

fold_is() { expect_eq "$1" "$2" "$(said_fold "$3")"; }
# fold_within <seconds> <in> <out>: the fold is a job of its own group, so an overrun is stopped with its jq.
fold_within() {
  local pid i=0
  set -m; ( said_fold "$(cat "$2")" > "$3" ) & pid=$!; set +m
  while kill -0 "$pid" 2>/dev/null; do
    [ "$((i++))" -lt "$1" ] || { kill -TERM -- "-$pid"; wait "$pid"; return 1; }
    sleep 1
  done
  wait "$pid"
}

section "FOLD — bytes kept, time by length"
fold_is "F1: spaces" 'a b c' '   a   b    c   '
fold_is "F2: tabs" 'a b c' $'a\tb\t\tc'
fold_is "F3: CR before LF" 'one two' $'one\r\ntwo\r\n'
fold_is "F4: control byte" 'a b' $'a\001b'
fold_is "F4: control byte alone on a line" 'a b' $'a\n\001\nb'
fold_is "F5: blank lines, each line trimmed" 'a b' $'  a  \n\n\n \r\n  b  '
fold_is "F6: no last line break" 'x y z w' $'x  y\nz  w'
fold_is "F6: only line breaks" '' $'\n\n\r\n'
fold_is "F6: not UTF-8" $'bad\xef\xbf\xbd\xef\xbf\xbdbytes more' $'bad\xff\xfebytes\nmore'

# Every third line 84 bytes, the rest 83, each ending in CR LF.
awk 'BEGIN { P = "  ab  \t"; while (length(P) < 99) P = P P
  for (i = 1; i <= 12000; i++) printf "%s\r\n", substr(P, 1, 81 + (i % 3 == 0)) }' > "$TMP/big.txt"
expect_eq "F7: 1,000,000 bytes in 12,000 lines" "1000000 12000" "$(wc -c < "$TMP/big.txt" | tr -d ' ') $(wc -l < "$TMP/big.txt" | tr -d ' ')"
# awk's own fold of it, for the length.
want="$(awk '{ gsub(/[ \t\r]+/, " "); sub(/^ /, ""); sub(/ $/, "") } $0 != "" { n += length($0) + (m++ > 0) } END { print n }' "$TMP/big.txt")"
SECONDS=0
fold_within 60 "$TMP/big.txt" "$TMP/big.out"; rc=$?
expect_status "F7: ends inside 60 s (took ${SECONDS})" 0 "$rc"
expect_eq "F7: the length the lines give" "$want" "$(tr -d '\n' < "$TMP/big.out" | wc -c | tr -d ' ')"

section "RULE — the person's words are a whole message they typed, typed after the ask when there is one"
# fails-when: a quote of a message counts, by any count of its words; a whole message typed before the ask counts.
RP="$TMP/project"; RC_CFG="$TMP/cfg"; RSID=rule-session
mkdir -p "$RP/.bionic/tmp" && git -C "$RP" init -q && RP="$(cd "$RP" && pwd -P)"
printf 'root=%s\nstarted=2026-01-01T09:59:00Z\ncwd=%s\n' "$BIONIC_SCRIPTS_DIR" "$RP" > "$RP/.bionic/tmp/loaded-$RSID.state"
bionic_need detect.sh project_slug || exit 1
RTX="$RC_CFG/projects/$(project_slug "$RP")/$RSID.jsonl"; mkdir -p "${RTX%/*}"
# rule_typed <instant> <message> -> the transcript holds <message> as a prompt the person typed at <instant>.
rule_typed() {
  jq -c --arg t "$2" --arg at "$1" '.message.content = $t | .timestamp = $at' "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/typed.jsonl" >> "$RTX"
}
# rule_rc <words> <act> [<ask instant>] -> user_said's exit, read in the project as its session.
rule_rc() {
  ( cd "$RP" && CLAUDE_CONFIG_DIR="$RC_CFG" CLAUDE_CODE_SESSION_ID="$RSID" user_said "$1" "" "$2" "${3:-}" >/dev/null 2>&1; echo $? )
}
cat "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/frame.jsonl" > "$RTX"
RN='Not approved yet. Fix T3 first.' RA='adopt the second row' T6=2026-06-01T00:00:00Z
rule_typed 2026-01-01T10:05:00.000Z "$RN"
rule_typed 2026-01-01T10:20:00.000Z $'approved,  but\nhold T3'
rule_typed 2026-01-01T10:30:00.000Z "$RA"
expect_eq "R1: the whole message, typed after the ask, is the person's (0)" "0" "$(rule_rc "$RA" plan 2026-01-01T10:25:00Z)"
expect_eq "R1b: …folded as typed, a line break and two spaces one space (0)" "0" "$(rule_rc 'approved, but hold T3' plan 2026-01-01T10:10:00Z)"
expect_eq "R2: three words of a refusal typed before the ask are not (1)" "1" "$(rule_rc 'Not approved yet' plan "$T6")"
expect_eq "R2b: …nor its other three words (1)" "1" "$(rule_rc 'Fix T3 first' plan "$T6")"
expect_eq "R2c: …nor the whole refusal, typed before the ask (1)" "1" "$(rule_rc "$RN" plan "$T6")"
expect_eq "R2d: …which for an act no ask is made for is the person's (0)" "0" "$(rule_rc "$RN" end)"
expect_eq "R3: one word lifted from a longer message typed after the ask is not (1)" "1" "$(rule_rc approved plan 2026-01-01T10:10:00Z)"
expect_eq "R3b: …nor three of its words (1)" "1" "$(rule_rc 'but hold T3' plan 2026-01-01T10:10:00Z)"
expect_eq "R4: with no ask, three words of a message are not the person's (1)" "1" "$(rule_rc 'the second row' end)"
expect_eq "R4b: …nor one (1)" "1" "$(rule_rc approved end)"
rule_typed 2026-01-01T10:40:00.000Z 'approved | ship it'
expect_eq "R5: a message's bar is recorded as ¦, and that form is the message typed (0)" "approved ¦ ship it|0" "$(said_recorded 'approved | ship it')|$(rule_rc 'approved ¦ ship it' end)"

section "ACTS — whether an act's words must follow an open ask is the act's, in one table"
# fails-when: an act owed its ask is taken with none open; one with none is held to an instant; a caller's act is no row.
expect_eq "A1: the plan's approval with no ask open is refused whole message or not (4)" "4" "$(rule_rc "$RA" plan)"
for a in step0 step1 step2 release standing decision fourth-fix release-reply confirmation; do
  expect_eq "A1b: $a, owed its ask first, with none open (4)" "4" "$(rule_rc "$RA" "$a")"; done
expect_eq "A2: an act with no ask reads any whole message of the run, an instant given or not (0)" "0" "$(rule_rc "$RN" raise "$T6")"
expect_eq "A3: a row's approval typed before its ask is refused (1)…" "1" "$(rule_rc "$RN" approval "$T6")"
expect_eq "A3b: …and with no ask open (4)…" "4" "$(rule_rc "$RN" approval)"
expect_eq "A3c: …and typed after it, taken (0)" "0" "$(rule_rc "$RN" approval 2026-01-01T10:00:00Z)"
expect_eq "A4: an act the table does not list is refused (4)" "4" "$(rule_rc "$RA" no-such-act)"
# An act given by a variable is each literal the variable is assigned, or the case pattern that assigns it the name.
SA_CALLED="$(cd "$BIONIC_SCRIPTS_DIR" && cat hooks/session-poker.sh hooks/poker/*.sh payload/scripts/card.sh payload/scripts/lib/line.sh | /usr/bin/grep -v '^ *#' | awk '
  function ex(p,  c, b, e, i, o) { if (!match(p, /\[[0-9]+\]/)) return p " "; b = substr(p, 1, RSTART - 1); e = substr(p, RSTART + RLENGTH)
    c = substr(p, RSTART + 1, RLENGTH - 2); for (i = 1; i <= length(c); i++) o = o ex(b substr(c, i, 1) e); return o }
  { L[NR] = $0 }
  match($0, /(said_check|poker_said|poker_by) "?[a-z$][^" ]*|(said_by "\$3" "\$2"|user_said "\$w" "\$plan") [a-z-]+/) {
    a = substr($0, RSTART, RLENGTH); sub(/.* "?/, "", a)
    if (a ~ /^\$/) V[substr(a, 2)] = 1; else if (sub(/\$\{[A-Za-z_]+:\+/, " ", a)) { sub(/\}$/, "", a); split(a, h, " "); print h[1], h[1] h[2] } else print a }
  END { for (i = 1; i <= NR; i++) for (v in V) { s = L[i]
      while (match(s, "(^|[^A-Za-z0-9_$])" v "=\"?(\\$\\{" v ":-)?[a-z][a-z0-9-]*")) { b = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH); sub(/.*(=|:-)"?/, "", b); print b }
      if (match(L[i], "[a-z0-9|[\\]]+\\) " v "=\"\\$")) { b = substr(L[i], RSTART); sub(/\).*/, "", b); k = split(b, A, "|"); for (q = 1; q <= k; q++) printf "%s", ex(A[q]); print "" } } }' \
  | tr ' ' '\n' | /usr/bin/grep . | LC_ALL=C sort -u | paste -sd' ' -)"
expect_eq "A5: every act a caller names, literally or by a variable, is a row of the table" "" \
  "$(for a in $SA_CALLED; do printf '%s\n' "$SAID_ACTS" | cut -f1 | /usr/bin/grep -qx "$a" || printf '%s ' "$a"; done)"
expect_contains "A5b: …read from real callers: the release card's reply and the raise among them" "raise" "$SA_CALLED"
expect_contains "A5c: …and the release card's reply" "release-reply" "$SA_CALLED"
expect_eq "A5d: …and the acts given by a variable: the approve verb's, the drop's, the order's and the instruction's" "5" \
  "$(printf '%s\n' $SA_CALLED | /usr/bin/grep -cxE 'step1|confirmation|drop-unborn|order-lift|instruct-home')"

section "NUMBER — a number stands in the words as a whole word, or it is not the person's"
# fails-when: an id joined to digits holds a number; 3,000 is not 3000; a grant reads other than the word after its name.
num_is() { expect_eq "$1" "$2" "$(said_number "$3" "$4"; echo "rc=$?")"; }
num_is "N1: the number the message gives stands in it" $'2\nrc=0' 'Give T9 one more fix: fix-cap 2' 2
num_is "N1b: …and the task's id is no number of it" 'rc=1' 'Give T9 one more fix: fix-cap 2' 9
num_is "N2: 3,000 is 3000, its end punctuation dropped" $'3000\nrc=0' 'room to 3,000.' 3000
num_is "N2b: …stated as 3,000 too" $'3000\nrc=0' 'room to 3,000.' 3,000
num_is "N3: REQ-2 and 2-3 hold no 2" 'rc=1' 'REQ-2 then 2-3' 2
num_is "N3b: 1,2 is no number" 'rc=1' '1,2' 1
num_is "N4: an operand that is no number" 'rc=2' 'fix-cap 2' two
opt_is() { expect_eq "$1" "$2" "$(R="$3" LC_ALL=C awk "$_SAID_NUM_AWK"'BEGIN { print said_option(ENVIRON["R"], "D14") }')"; }
opt_is "O1: the word after D14: is its option" 2 'D14: 2'
opt_is "O1b: …and after D14 option" 2 'D14 option 2'
opt_is "O1c: …and after D14:, joined" 2 'D14:2'
opt_is "O1d: a bare number with no decision named is the option" 2 '2.'
opt_is "O2: a question about D14 naming T2 gives no option" '' 'D13: 1. D14: what about T2 first?'
opt_is "O2b: …nor one naming REQ-2" '' 'D14: not until REQ-2 is settled'
opt_is "O2c: …nor D14 named last" '' 'D13: 1, and a question on D14'
opt_is "O2d: …nor words with no decision named" '' 'option 2'
finish
