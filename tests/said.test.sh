#!/bin/bash
# `said_fold` (payload/scripts/lib/said.sh), the one fold of white space: its bytes on the hard texts, and its time
# on a text the size of the changelog. Hermetic: it reads no live ~/.claude and no network.
# Usage: bash tests/said.test.sh
#
# Sections:
#   §FOLD  runs of white space, a tab, a carriage return, a control byte, blank lines, no last line break, bytes that
#          are not UTF-8, and a text of 1,000,000 bytes in 12,000 lines

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

command -v jq >/dev/null 2>&1 || { echo "said.test.sh: jq is required"; exit 1; }
. "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/said.sh" || exit 1

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# fold_is <label> <expected> <text> — the fold of the text, read through $(), is the bytes written beside the case.
fold_is() { expect_eq "$1" "$2" "$(said_fold "$3")"; }

# fold_within <seconds> <text file> <out file> -> 0 when the fold of the file's text ends inside the limit. The fold runs
# as a job of its own group, so a fold that overruns is stopped with its jq.
fold_within() {
  local pid i=0
  set -m
  ( said_fold "$(cat "$2")" > "$3" ) &
  pid=$!
  set +m
  while kill -0 "$pid" 2>/dev/null; do
    [ "$i" -lt "$1" ] || { kill -TERM -- "-$pid" 2>/dev/null; wait "$pid" 2>/dev/null; return 1; }
    sleep 1; i=$((i + 1))
  done
  wait "$pid"
}

section "FOLD — the fold keeps its bytes and its time follows the text's length"

fold_is "F1: runs of spaces become one, the ends trimmed" 'a b c' '   a   b    c   '
fold_is "F2: a tab, or two, is one space" 'a b c' $'a\tb\t\tc'
fold_is "F3: a carriage return before the line break is no part of the line" 'one two' $'one\r\ntwo\r\n'
fold_is "F4: a control byte (0x01) is one space" 'a b' $'a\001b'
fold_is "F4: a line holding only a control byte adds nothing" 'a b' $'a\n\001\nb'
fold_is "F4: a line's own ends are trimmed before the lines are joined" 'a b' $'  a  \n  b  '
fold_is "F5: blank lines between lines make one space" 'a b' $'a\n\n\n   \n\r\nb'
fold_is "F6: no last line break still folds the last line" 'x y z w' $'x  y\nz  w'
fold_is "F6: an empty text gives no bytes" '' ''
fold_is "F6: a text of only line breaks gives no bytes" '' $'\n\n\r\n'
fold_is "F6: a text with no line break at all" 'p q' $'  p \t q  '
fold_is "F6: bytes that are not UTF-8 are replaced as ever" $'bad\xef\xbf\xbd\xef\xbf\xbdbytes more' $'bad\xff\xfebytes\nmore'

# F7: 1,000,000 bytes in 12,000 lines (4,000 of 84 bytes and the rest of 83, each with its carriage return and line break), every line
# holding words set apart by runs of spaces, a tab and a carriage return.
awk 'BEGIN { for (i = 1; i <= 12000; i++) {
    want = (i <= 4000 ? 84 : 83); s = "  "
    while (length(s) < want - 2) s = s "wd" i % 10 "  \t"
    printf "%s\r\n", substr(s, 1, want - 2) }
  }' > "$TMP/big.txt"
expect_eq "F7: the text is 1,000,000 bytes in 12,000 lines" "1000000 12000" "$(wc -c < "$TMP/big.txt" | tr -d ' ') $(wc -l < "$TMP/big.txt" | tr -d ' ')"
# awk's own fold of the same text: each line's white space made one space and trimmed, the empty lines left out, the rest
# joined by one space.
want="$(awk '{ gsub(/[ \t\r]+/, " "); sub(/^ /, ""); sub(/ $/, "") } $0 != "" { n += length($0) + (m++ > 0) } END { print n }' "$TMP/big.txt")"
SECONDS=0
fold_within 60 "$TMP/big.txt" "$TMP/big.out"; rc=$?
expect_status "F7: the fold of the 1,000,000 bytes ends inside 60 seconds (took ${SECONDS})" 0 "$rc"
expect_eq "F7: it folds to the length the lines give" "$want" "$(tr -d '\n' < "$TMP/big.out" | wc -c | tr -d ' ')"

finish
