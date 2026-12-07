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

# F7: every third line 84 bytes, the rest 83, each ending in CR LF.
awk 'BEGIN { P = "  ab  \t"; while (length(P) < 99) P = P P
  for (i = 1; i <= 12000; i++) printf "%s\r\n", substr(P, 1, 81 + (i % 3 == 0)) }' > "$TMP/big.txt"
expect_eq "F7: 1,000,000 bytes in 12,000 lines" "1000000 12000" "$(wc -c < "$TMP/big.txt" | tr -d ' ') $(wc -l < "$TMP/big.txt" | tr -d ' ')"
# awk's own fold of it, for the length.
want="$(awk '{ gsub(/[ \t\r]+/, " "); sub(/^ /, ""); sub(/ $/, "") } $0 != "" { n += length($0) + (m++ > 0) } END { print n }' "$TMP/big.txt")"
SECONDS=0
fold_within 60 "$TMP/big.txt" "$TMP/big.out"; rc=$?
expect_status "F7: ends inside 60 s (took ${SECONDS})" 0 "$rc"
expect_eq "F7: the length the lines give" "$want" "$(tr -d '\n' < "$TMP/big.out" | wc -c | tr -d ' ')"
finish
