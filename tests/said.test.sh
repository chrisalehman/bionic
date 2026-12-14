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
# rule_rc <words> [<ask instant>] -> user_said's exit, read in the project as its session.
rule_rc() {
  ( cd "$RP" && CLAUDE_CONFIG_DIR="$RC_CFG" CLAUDE_CODE_SESSION_ID="$RSID" user_said "$1" "" "${2:-}" >/dev/null 2>&1; echo $? )
}
cat "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/frame.jsonl" > "$RTX"
rule_typed 2026-01-01T10:05:00.000Z 'Not approved yet. Fix T3 first.'
rule_typed 2026-01-01T10:20:00.000Z $'approved,  but\nhold T3'
rule_typed 2026-01-01T10:30:00.000Z 'adopt the second row'
expect_eq "R1: the whole message, typed after the ask, is the person's (0)" "0" "$(rule_rc 'adopt the second row' 2026-01-01T10:25:00Z)"
expect_eq "R1b: …folded as typed, a line break and two spaces one space (0)" "0" "$(rule_rc 'approved, but hold T3' 2026-01-01T10:10:00Z)"
expect_eq "R2: three words of a refusal typed before the ask are not (1)" "1" "$(rule_rc 'Not approved yet' 2026-06-01T00:00:00Z)"
expect_eq "R2b: …nor its other three words (1)" "1" "$(rule_rc 'Fix T3 first' 2026-06-01T00:00:00Z)"
expect_eq "R2c: …nor the whole refusal, typed before the ask (1)" "1" "$(rule_rc 'Not approved yet. Fix T3 first.' 2026-06-01T00:00:00Z)"
expect_eq "R2d: …which with no ask is the person's (0)" "0" "$(rule_rc 'Not approved yet. Fix T3 first.')"
expect_eq "R3: one word lifted from a longer message typed after the ask is not (1)" "1" "$(rule_rc approved 2026-01-01T10:10:00Z)"
expect_eq "R3b: …nor three of its words (1)" "1" "$(rule_rc 'but hold T3' 2026-01-01T10:10:00Z)"
expect_eq "R4: with no ask, three words of a message are not the person's (1)" "1" "$(rule_rc 'the second row')"
expect_eq "R4b: …nor one (1)" "1" "$(rule_rc approved)"
finish
