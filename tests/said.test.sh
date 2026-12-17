#!/bin/bash
# lib/said.sh: said_fold's bytes and time, the one reader, and its questions.
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/said.sh" || exit 1
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

fold_is() { expect_eq "$1" "$2" "$(said_fold "$3")"; }
# fold_within <seconds> <in> <out>: the fold runs in its own group, so an overrun is stopped with its jq.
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
want="$(awk '{ gsub(/[ \t\r]+/, " "); sub(/^ /, ""); sub(/ $/, "") } $0 != "" { n += length($0) + (m++ > 0) } END { print n }' "$TMP/big.txt")"
SECONDS=0
fold_within 60 "$TMP/big.txt" "$TMP/big.out"; rc=$?
expect_status "F7: ends inside 60 s (took ${SECONDS})" 0 "$rc"
expect_eq "F7: the length the lines give" "$want" "$(tr -d '\n' < "$TMP/big.out" | wc -c | tr -d ' ')"

RP="$TMP/project"; RC_CFG="$TMP/cfg"; RSID=rule-session
mkdir -p "$RP/.bionic/tmp" && git -C "$RP" init -q && RP="$(cd "$RP" && pwd -P)"
printf 'root=%s\nstarted=2026-01-01T09:59:00Z\ncwd=%s\n' "$BIONIC_SCRIPTS_DIR" "$RP" > "$RP/.bionic/tmp/loaded-$RSID.state"
bionic_need detect.sh project_slug || exit 1
RTX="$RC_CFG/projects/$(project_slug "$RP")/$RSID.jsonl"; mkdir -p "${RTX%/*}"
expect_eq "F8: a message's bar is recorded as ¦" "approved ¦ ship it" "$(said_recorded 'approved | ship it')"

section "ONE-READER — the person's words are read by lib/said.sh alone, and no checker of words given is left"
# fails-when: code outside the reader tells a typed entry by origin, a caller names a said.sh function reading words
# another way, or anything names a deleted checker.
or_code() { (cd "$BIONIC_SCRIPTS_DIR" && find hooks payload/scripts -name '*.sh' -type f | LC_ALL=C sort); }
OR_HUMAN="$(cd "$BIONIC_SCRIPTS_DIR" && or_code | xargs /usr/bin/grep -lE 'origin[?]?\.kind|"kind":"human"' 2>/dev/null)"
expect_eq "OR1: only lib/said.sh tells the person's typed entry by its origin" "payload/scripts/lib/said.sh" "$OR_HUMAN"
OR_FNS="$(/usr/bin/grep -oE '^_?[A-Za-z_]+\(\)' "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/said.sh" | tr -d '()' | /usr/bin/grep -v '^_' | paste -sd'|' -)"
OR_CALLS="$(cd "$BIONIC_SCRIPTS_DIR" && or_code | /usr/bin/grep -vx payload/scripts/lib/said.sh | xargs /usr/bin/grep -hoE "(^|[^A-Za-z0-9_])($OR_FNS)([^A-Za-z0-9_]|\$)" \
  | /usr/bin/grep -oE "$OR_FNS" | LC_ALL=C sort -u)"
expect_contains "OR2: callers outside the reader ask its answer question" "said_answer" "$OR_CALLS"
expect_eq "OR2b: …and every said.sh function they call is the reader's, the person's name, a fold or a reader of tool calls" "" \
  "$(printf '%s\n' "$OR_CALLS" | /usr/bin/grep -vxE 'person_name|said_(answer|messages|door|states|approval_answers|fold|recorded|number|marker|transcripts|failed)')"
OR_GONE='(^|[^A-Za-z0-9_])(user_said|said_check|poker_said|said_by|poker_by|said_refuse|SAID_ACTS|said_act)([^A-Za-z0-9_]|$)'
OR_LEFT="$(cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -rlE "$OR_GONE" hooks payload/scripts tests/*.sh tests/lib tests/CENSUS.md tests/fixtures/transcript-move skills agents 2>/dev/null | /usr/bin/grep -vx tests/said.test.sh)"
expect_eq "OR3: no code, suite, census or page names a deleted checker" "" "$OR_LEFT"
expect_contains "OR3b: …the same search finds the reader where it is named" "payload/scripts/lib/said.sh" \
  "$(cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -rlE "${OR_GONE/user_said/said_answer}" payload/scripts)"
# fails-when: an approval's word is spelled outside said_approval_answers, or a round's reader tests it itself.
OR_APP="$(cd "$BIONIC_SCRIPTS_DIR" && or_code | xargs /usr/bin/grep -hE -- '--answers "?(approved|\$\(said_approval)|"\$AP_RK" approved|in approved[|]')"
expect_eq "OR4: every approval's ask states said_approval_answers, and no reader spells its word" "" "$(/usr/bin/grep -v said_approval <<< "$OR_APP")"
expect_contains "OR4b: …the same search finds the openers that call it" said_approval_answers "$OR_APP"
OR_L=payload/scripts/lib
expect_eq "OR5: each reader of an ask's open round calls ask_open, the two searching the answers other open asks state call ask_held, and none tests a round open itself" \
  "1 1 0|1 0 0|1 0 0|1 0 0|0 1 0" "$(for f in $OR_L/owed.sh:owed_open $OR_L/owed.sh:owed_answers_of $OR_L/owed.sh:owed_drawn $OR_L/said.sh:said_answer hooks/poker/proof.sh:release_taken; do
    awk -v f="${f#*:}() {" '!b && (i = index($0, f)) && substr($0, 1, i - 1) ~ /^ *$/ { b = 1; e = substr($0, 1, i - 1) "}" }
      b { o += gsub(/ask_open\(/, ""); h += gsub(/ask_held\(/, ""); s += gsub(/"state"\) == "open"/, "") } b && $0 == e { print o + 0, h + 0, s + 0; exit }' "$BIONIC_SCRIPTS_DIR/${f%%:*}"; done | paste -sd'|' -)"

section "NUMBER — a number stands in the words as a whole word, or it is not the person's"
# fails-when: an id joined to digits holds a number; 3,000 is not 3000.
num_is() { expect_eq "$1" "$2" "$(said_number "$3" "$4"; echo "rc=$?")"; }
num_is "N1: the number the message gives stands in it" $'2\nrc=0' 'Give T9 one more fix: fix-cap 2' 2
num_is "N1b: …and the task's id is no number of it" 'rc=1' 'Give T9 one more fix: fix-cap 2' 9
num_is "N2: 3,000 is 3000, its end punctuation dropped" $'3000\nrc=0' 'room to 3,000.' 3000
num_is "N2b: …stated as 3,000 too" $'3000\nrc=0' 'room to 3,000.' 3,000
num_is "N3: REQ-2 and 2-3 hold no 2" 'rc=1' 'REQ-2 then 2-3' 2
num_is "N3b: 1,2 is no number" 'rc=1' '1,2' 1
num_is "N4: an operand that is no number" 'rc=2' 'fix-cap 2' two
# fails-when: a slot reads a number by a rule of its own beside _SAID_NUM_AWK's.
expect_eq "N5: said.sh rules a number's thousands in _SAID_NUM_AWK alone" "in" "$(awk '/^_SAID_NUM_AWK=/ { n = 1 } /,\[0-9\]/ { print n ? "in" : "out" }
  n && /^  }.$/ { n = 0 }' "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/said.sh" | LC_ALL=C sort -u | paste -sd' ' -)"

# The asks below open in a run of their own, at a pinned instant, through lib/owed.sh.
bionic_need owed.sh owed_open && bionic_need log.sh log_append || exit 1
. "$(dirname "$0")/lib/plan-fixture.sh"
SW_FX="$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move" SW_N=0
# sw_world <name> -> SW_PLAN; the transcript holds the frame alone.
sw_world() { SW_PLAN="$(plan_fixture --current 4 "$RP/.bionic/docs/plans/epic-99-said/$1.plan.md" wave)" && cat "$SW_FX/frame.jsonl" > "$RTX"; }
# sw_owed <instant> <function> <arg>... -> run in the world's run at <instant>.
sw_owed() {
  local at="$1"; shift
  ( cd "$RP" && OWED_ROOT="$RP" OWED_PLAN="$SW_PLAN" OWED_SID="$RSID" BIONIC_NOW_EPOCH="$(iso_epoch "$at")" "$@" 2>/dev/null )
}
sw_open() { sw_owed "$1" owed_open --answers "$3" "$2" "ask $2" "Answer $2?" >/dev/null; }  # <instant> <key> <answers>
sw_step2() { sw_open "$SW_ASK" approve:step2 approved; }
# sw_add <fixture> <instant> [<jq>] -> its entries at <instant>, jq applied, each a new id SW_ID.
sw_add() {
  SW_N=$((SW_N + 1)); SW_ID="$(printf '90000000-0000-4000-8000-%012d' "$SW_N")"
  jq -c --arg at "$2" --arg u "$SW_ID" ".timestamp = \$at | .uuid = \$u | ${3:-.}" "$SW_FX/$1.jsonl" >> "$RTX"
}
sw_typed() { SW_T="$2" sw_add typed "$1" '.message.content = env.SW_T'; }  # <instant> <message>, as the person typed it
# sw_said <function> [<key>] -> `<rc>|<words>|<id>|<n>|<value>`, read as the project's session.
sw_said() { ( cd "$RP" && export CLAUDE_CONFIG_DIR="$RC_CFG" CLAUDE_CODE_SESSION_ID="$RSID"; "$1" ${2:+"$2"} "$SW_PLAN" "$RP" 2>/dev/null; printf '%s|%s|%s|%s|%s' "$?" "$SAID_WORDS" "$SAID_MESSAGE" "$SAID_NUM" "$SAID_REPLY" ); }
sw_answer() { sw_said said_answer "$1" | cut -d'|' -f1-3; }
# sw_latest -> the latest message said_states reads, before any wording is compared.
sw_latest() { sw_said _sw_latest_read | cut -d'|' -f1-3; }
_sw_latest_read() { _said_read "$1" "$2" - - ""; }
# sw_msgs <key> -> `<rc>|` then `<id>=<answer>=<typed>;` per message.
sw_msgs() { ( cd "$RP" && CLAUDE_CONFIG_DIR="$RC_CFG" CLAUDE_CODE_SESSION_ID="$RSID" said_messages "$1" "$SW_PLAN" "$RP" 2>/dev/null; printf '%s|' "$?"
  printf '%s' "$SAID_LINES" | awk -F'\037' -v s="$RSID" '$1 == s { printf "%s=%s=%s;", $2, $3, $6 }' ); }
SW_ASK=2026-01-01T10:10:00Z

section "NEWEST — the answer is the newest unused message typed after the ask that equals one of its answers"
# fails-when: the first match is kept ("D6: 1" then "D6: 2" reads 1); a match before the ask, or an earlier session's,
# wins; a slot's newest number is not read.
sw_world said-newest
sw_typed 2026-01-01T10:05:00.000Z approved
sw_step2
sw_typed 2026-01-01T10:12:00.000Z 'Hold on'
# A second ask taking the same answer, which owed_open never writes: the used id alone parts them.
RUN_LOG="$(run_log "$SW_PLAN")" LOG_AT=2026-01-01T10:11:00Z log_append ask key=approve:other sent=- 'title=ask other' 'prompt=Answer?' answers=approved >/dev/null 2>&1
sw_typed 2026-01-01T10:15:00.000Z approved; NW_OLD="$SW_ID"
sw_typed 2026-01-01T10:20:00.000Z $'approved\n'; NW_ID="$SW_ID"
sw_typed 2026-01-01T10:21:00.000Z 'Hold on'
expect_eq "NW1: the 10:20 message, whole and folded, with its id" "0|approved|$NW_ID" "$(sw_answer approve:step2)"
sw_owed 2026-01-01T10:22:00Z owed_close approve:step2 approve "" "$NW_ID"
expect_eq "NW1b: …and once a close uses it, the newest unused one answers the other ask" "0|approved|$NW_OLD" "$(sw_answer approve:other)"
sw_world said-newest-decision
sw_open "$SW_ASK" decide:D6 '1;2'
sw_typed 2026-01-01T10:11:00.000Z 'D6: 1'
sw_typed 2026-01-01T10:11:02.000Z 'D6: 2'; NW_D="$SW_ID"
expect_eq "NW2: D6: 1 then D6: 2, two seconds apart, is 2" "0|2|$NW_D" "$(sw_answer decide:D6)"
sw_world said-newest-slot
sw_open "$SW_ASK" approve:size-room 'size-room <n>'
sw_typed 2026-01-01T10:11:00.000Z 'size-room 2,000'
sw_typed 2026-01-01T10:12:00.000Z 'size-room 3,000'; NW_S="$SW_ID"
sw_typed 2026-01-01T10:13:00.000Z 'size-room 2-3'
expect_eq "NW3: of two slot answers the newest that stands, its number read" "0|size-room 3,000|$NW_S|3000" "$(sw_said said_answer approve:size-room | cut -d'|' -f1-4)"
# The run's sessions in bind order stand in for lib/binding.sh's list.
sw_world said-newest-sessions
NW_PRE=pre-session
printf 'root=%s\nstarted=2026-01-01T09:58:00Z\ncwd=%s\n' "$BIONIC_SCRIPTS_DIR" "$RP" > "$RP/.bionic/tmp/loaded-$NW_PRE.state"
sw_open "$SW_ASK" decide:D7 '1;2'
NW_RTX="$RTX"; RTX="${RTX%/*}/$NW_PRE.jsonl"; cat "$SW_FX/frame.jsonl" > "$RTX"
sw_typed 2026-01-01T10:11:00.000Z 'D7: 1'; NW_P="$SW_ID"
RTX="$NW_RTX"
sw_two() { ( _said_sessions() { printf '%s\n' "$NW_PRE" "$RSID"; }; sw_answer "$1" ); }
expect_eq "NW4: the predecessor session's answer, read alone" "0|1|$NW_P" "$(sw_two decide:D7)"
sw_typed 2026-01-01T10:12:00.000Z 'D7: 2'; NW_T="$SW_ID"
expect_eq "NW4b: …this session's newer answer wins over it" "0|2|$NW_T" "$(sw_two decide:D7)"

section "NON-ANSWER — a message equal to none of the ask's answers records nothing and leaves it open"
# fails-when: the first message after the ask is taken when none matches, or the read writes the log.
sw_world said-non
sw_step2
sw_typed 2026-01-01T10:12:00.000Z "Hold on. I don't understand."
NA_LOG="$(run_log "$SW_PLAN")"; NA_N="$(wc -l < "$NA_LOG")"
expect_eq "NA1: no answer" "1||" "$(sw_answer approve:step2)"
expect_eq "NA1b: …the log as it was" "$NA_N" "$(wc -l < "$NA_LOG")"
expect_contains "NA1c: …and the ask open" "approve:step2" "$(sw_owed "$SW_ASK" owed_list | cut -f1)"
sw_typed 2026-01-01T10:14:00.000Z approved
expect_eq "NA2: one of its answers typed after it is the answer" "0|approved|$SW_ID" "$(sw_answer approve:step2)"
expect_eq "NA2b: …and reading it still writes nothing" "$NA_N" "$(wc -l < "$NA_LOG")"

section "HOSTILE — a refusal holding the word, words typed before the ask, and words the person did not type are none"
# fails-when: the match is containment; a message in the ask's second, before it, or not typed counts.
sw_world said-hostile
sw_step2
sw_typed 2026-01-01T10:09:59.000Z approved
sw_typed 2026-01-01T10:10:00.500Z approved
sw_typed 2026-01-01T10:11:00.000Z 'not approved'
sw_typed 2026-01-01T10:11:30.000Z 'approved, but fix this first'
expect_eq "H1: a refusal holding the word, and the word before the ask or in its second, are none" "1||" "$(sw_answer approve:step2)"
sw_typed 2026-01-01T10:10:01.000Z approved
expect_eq "H1b: …the word in the next second is the answer" "0|approved|$SW_ID" "$(sw_answer approve:step2)"
sw_world said-hostile-kinds
SW_D='defer the flag wording until the next wave, it can wait'
sw_open "$SW_ASK" waive:kinds "$SW_D"
for f in pasted teammate peer peer-queued orchestrator tool-result hook-context sidechain sdk slash-bare compact enqueued; do
  sw_add "$f" 2026-01-01T10:11:00.000Z; done
expect_eq "H2: the answer in an entry the person did not type, or pasted, or not yet delivered, is none" "1||" "$(sw_answer waive:kinds)"
SW_T="$SW_D" sw_add queued 2026-01-01T10:12:00.000Z '.attachment.prompt = env.SW_T'
expect_eq "H2b: …the same words delivered as typed are the answer" "0|$SW_D|$SW_ID" "$(sw_answer waive:kinds)"

section "PASTED — a message is compared whole, a pasted block in it; its record shows each block as [pasted]"
# fails-when: a pasted block is cut before comparing, so "approved" above a paste, or a paste of the answer alone,
# approves; the mixed message leaves the ask open; the record holds the paste or loses the mark.
sw_paste() { SW_T="$2"$'\n<pasted_content id="p9">\n'"$3"$'\n</pasted_content id="p9">'"${4:+$'\n'$4}" sw_add typed "$1" '.message.content = env.SW_T'; }  # <instant> <above> <block> [<below>]
sw_world said-pasted
sw_open "$SW_ASK" approve:release approved
sw_paste 2026-01-01T10:11:00.000Z approved $'ERROR line 1\napproved\nline 3'; PS_MIX="$SW_ID"
sw_paste 2026-01-01T10:11:30.000Z '' approved
expect_eq "PS1: approved above a pasted log, and a paste of approved alone, answer nothing" "1||" "$(sw_answer approve:release)"
expect_contains "PS1b: …and the ask stays open" "approve:release" "$(sw_owed "$SW_ASK" owed_list | cut -f1)"
sw_typed 2026-01-01T10:12:00.000Z 'Approved.'; PS_ID="$SW_ID"
expect_eq "PS2: the next plain answer is taken" "0|approved|$PS_ID" "$(sw_answer approve:release)"
sw_paste 2026-01-01T10:13:00.000Z 'read this' 'a page of text' 'please'
expect_eq "PS3: the record of a pasted message keeps the words typed and marks the block" "0|read this [pasted] please|$SW_ID" "$(sw_latest)"
SW_T=$'see\n<pasted_content id="a">\none\n</pasted_content id="a">\nand\n<pasted_content id="b">\ntwo\n</pasted_content id="b">\nboth' \
  sw_add typed 2026-01-01T10:14:00.000Z '.message.content = env.SW_T'
expect_eq "PS3b: …each block marked, the words between kept" "0|see [pasted] and [pasted] both|$SW_ID" "$(sw_latest)"
sw_world said-pasted-msgs
sw_open "$SW_ASK" reply:release 'approved;all default'
sw_paste 2026-01-01T10:11:00.000Z 'all default' 'the card as I read it'
expect_eq "PS4: a verb reading every message reads the mixed one whole, marked" \
  "0|$SW_ID=all default [pasted]=all default [pasted];" "$(sw_msgs reply:release)"

section "OWN-ANSWERS — a message answers the ask whose own answers it equals"
# fails-when: the union of the open asks' answers is matched, so 2 answers the approval.
sw_world said-own
sw_step2
sw_open "$SW_ASK" decide:D3 '1;2'
sw_typed 2026-01-01T10:12:00.000Z 2
expect_eq "OA1: 2 answers the decision" "0|2|$SW_ID" "$(sw_answer decide:D3)"
expect_eq "OA1b: …and not the approval" "1||" "$(sw_answer approve:step2)"

section "TWO-OPEN — with two asks open, a reply to one leaves the other; a decision's named answer is its own"
# fails-when: one reply answers both, or a bare option answers one ask from a message naming another.
sw_world said-two
sw_open "$SW_ASK" decide:D3 '1;2'
sw_step2
sw_open "$SW_ASK" decide:D4 '1;2'
expect_eq "TO0: D4 opened while D3 holds 1 and 2 states them with its name" "D4: 1;D4: 2" "$(sw_owed "$SW_ASK" owed_answers_of decide:D4 | paste -sd';' -)"
sw_typed 2026-01-01T10:12:00.000Z approved; TO_A="$SW_ID"
sw_typed 2026-01-01T10:13:00.000Z 'D4: 2'; TO_D="$SW_ID"
expect_eq "TO1: approved answers the approval" "0|approved|$TO_A" "$(sw_answer approve:step2)"
expect_eq "TO2: D4: 2 answers D4" "0|D4: 2|$TO_D" "$(sw_answer decide:D4)"
expect_eq "TO3: …and neither answers D3" "1||" "$(sw_answer decide:D3)"
sw_typed 2026-01-01T10:14:00.000Z 1
expect_eq "TO3b: …which its own answer does" "0|1|$SW_ID" "$(sw_answer decide:D3)"

section "ADDRESS — a reply may open on its ask's own name and a colon; one naming another ask answers nothing here"
# fails-when: "D3: 2" answers nothing; a reply naming another ask answers this one; a bare number of the first of two
# decisions answers the second.
sw_world said-address
sw_open "$SW_ASK" decide:D3 '1;2'
sw_typed 2026-01-01T10:11:00.000Z 'D4: 2'
expect_eq "AD1: a reply naming another ask answers nothing here" "1||" "$(sw_answer decide:D3)"
sw_typed 2026-01-01T10:12:00.000Z 'd3:  2.'
expect_eq "AD1b: …one opening on its own name answers it, the answer read as stated" "0|2|$SW_ID" "$(sw_answer decide:D3)"
sw_open "$SW_ASK" approve:release approved
sw_typed 2026-01-01T10:13:00.000Z 'release: approved'
expect_eq "AD1c: …for every ask, stated bare or not" "0|approved|$SW_ID" "$(sw_answer approve:release)"
sw_world said-address-two
sw_open "$SW_ASK" decide:D3 '1;2'
sw_open "$SW_ASK" decide:D4 '1;2'
sw_typed 2026-01-01T10:11:00.000Z 1
expect_eq "AD2: with two decisions open, a bare number the first holds never answers the second" "1||" "$(sw_answer decide:D4)"
expect_eq "AD2b: …and answers the first" "0|1|$SW_ID" "$(sw_answer decide:D3)"
# fails-when: the name matches only with a space after its colon ("D7:1" answers nothing); or reading past the name,
# "D6:1" answers D7, or "D7:1" answers where 1 is no answer of D7.
sw_typed 2026-01-01T10:12:00.000Z 'D4:2'
expect_eq "AD3: the name and its colon with no space answer the ask it names, its answers named for it" "0|$SW_ID" "$(sw_answer decide:D4 | cut -d'|' -f1,3)"
sw_world said-address-tight
sw_open "$SW_ASK" decide:D7 '1;2'
sw_typed 2026-01-01T10:11:00.000Z 'D6:1'
expect_eq "AD3b: \"D6:1\" answers nothing for D7" "1||" "$(sw_answer decide:D7)"
sw_typed 2026-01-01T10:12:00.000Z 'D7:1'
expect_eq "AD3c: \"D7:1\" answers D7, the answer read as stated" "0|1|$SW_ID" "$(sw_answer decide:D7)"
sw_world said-address-not-one
sw_open "$SW_ASK" decide:D7 '2;3'
sw_typed 2026-01-01T10:11:00.000Z 'D7:1'
expect_eq "AD3d: \"D7:1\" answers nothing where 1 is no answer of D7" "1||" "$(sw_answer decide:D7)"
sw_typed 2026-01-01T10:12:00.000Z 'D7:3'
expect_eq "AD3e: …and \"D7:3\" does" "0|3|$SW_ID" "$(sw_answer decide:D7)"

section "SLOT — an answer's <n> stands for one whole number, and the number read is the message's"
# fails-when: a slot takes words around the number, a non-number or a bare number; other words are a pattern; the
# number read is not the message's.
sw_n() { sw_said said_answer "$1" | cut -d'|' -f1-4; }
sw_world said-slot
sw_open "$SW_ASK" approve:size-room 'size-room <n>'
sw_open "$SW_ASK" raise:fix-cap 'raise fix.cap to <n>'
sw_open "$SW_ASK" approve:bare '<n>'
for w in size-room 'size-room 2-3' 'size-room 1,2' 'size-room 22,000 please' 'size-room 22,000..' 'size-room T9' 22,000 \
         'raise fixXcap to 4'; do sw_typed 2026-01-01T10:11:00.000Z "$w"; done
expect_eq "SL1: no number, a part that is none, words around it, or a bare number answer nothing" "1|||" "$(sw_n approve:size-room)"
expect_eq "SL1b: …the answer's other words are words, never a pattern" "1|||" "$(sw_n raise:fix-cap)"
expect_eq "SL1c: …and an answer that is the slot alone takes no bare number" "1|||" "$(sw_n approve:bare)"
sw_typed 2026-01-01T10:12:00.000Z $'size-room   22,000\n'; SL_ID="$SW_ID"
sw_typed 2026-01-01T10:12:30.000Z 'raise fix.cap to 007'; SL_R="$SW_ID"
expect_eq "SL2: the message with the number where <n> stands, folded, its number with no comma" "0|size-room 22,000|$SL_ID|22000" "$(sw_n approve:size-room)"
expect_eq "SL2b: …a slot inside the answer reads the number there, as written in digits" "0|raise fix.cap to 007|$SL_R|7" "$(sw_n raise:fix-cap)"
expect_eq "SL3: an answer with no slot sets no number" "0" "$(sw_step2; sw_typed 2026-01-01T10:13:00.000Z approved; sw_n approve:step2 | cut -d'|' -f1,4 | tr -d '|')"

section "YES — an ask that proposes takes yes as its first answer; one that proposes nothing, or leaves the machine, does not"
# fails-when: yes is not the proposal; a number's ask takes no 1, or an approval does; a second ask's yes states it bare;
# the release, a waiver or a goal takes yes; capitals or a closing stop break a match.
sw_prop() { sw_owed "$1" owed_open --answers "$3" --proposes "$2" "ask $2" "Answer $2?" >/dev/null; }  # <instant> <key> <answers>
sw_y() { sw_said said_answer "$1"; }
sw_ans() { sw_owed "$SW_ASK" owed_answers_of "$1" | paste -sd';' -; }
sw_world said-yes
sw_prop "$SW_ASK" approve:step2 approved
expect_eq "YS1: an approval that proposes states yes after its answer, and no 1" "approved;yes" "$(sw_ans approve:step2)"
sw_typed 2026-01-01T10:11:00.000Z yes; YS_ID="$SW_ID"
expect_eq "YS1b: yes is its first answer, the message handed back as one value, its id and its typed words" "0|approved|$YS_ID||$YS_ID yes" "$(sw_y approve:step2)"
sw_owed 2026-01-01T10:12:00Z eval 'CLAUDE_CONFIG_DIR="$RC_CFG" CLAUDE_CODE_SESSION_ID="$RSID" said_answer approve:step2 "$SW_PLAN" "$RP" \
  && owed_close approve:step2 approve "" "$SAID_REPLY"'
sw_close() { /usr/bin/grep -F "|key=$1|" "$(run_log "$SW_PLAN")" | /usr/bin/grep -F '|reply=approve|' | /usr/bin/grep -F "|message=$YS_ID"; }  # <key>
expect_eq "YS1c: the close given the value holds the message's id and the word typed" "1" "$(sw_close approve:step2 | /usr/bin/grep -c '|typed=yes')"
sw_prop "$SW_ASK" approve:step1 approved
sw_owed 2026-01-01T10:13:00Z owed_close approve:step1 approve "" "$YS_ID"
expect_eq "YS1d: …and a close given an id alone holds the id and no typed words" "1|0" \
  "$(sw_close approve:step1 | /usr/bin/grep -c .)|$(sw_close approve:step1 | /usr/bin/grep -c 'typed=')"
sw_prop "$SW_ASK" approve:step0 approved
sw_owed 2026-01-01T10:14:00Z owed_close approve:step0 approve "" "$YS_ID yes, that one"
expect_eq "YS1e: a close given the value with no read before it, as the reply's, keeps the words typed" \
  "1" "$(sw_close approve:step0 | /usr/bin/grep -c '|typed=yes, that one')"
sw_world said-yes-budget
sw_prop "$SW_ASK" budget:tests 'raise tests to 1,300;raise tests to <n>'
expect_eq "YS2: a budget's ask proposes its number first, keeps the slot, and takes yes and 1" \
  "raise tests to 1,300;raise tests to <n>;yes;1" "$(sw_ans budget:tests)"
sw_typed 2026-01-01T10:11:00.000Z 1
expect_eq "YS2b: 1 is the raise it proposes, at its number" "0|raise tests to 1,300|$SW_ID|1300|$SW_ID 1" "$(sw_y budget:tests)"
sw_world said-yes-other
sw_prop "$SW_ASK" budget:tests 'raise tests to 1,300;raise tests to <n>'
sw_typed 2026-01-01T10:11:00.000Z 'raise tests to 2,000'
expect_eq "YS2c: …and another number is the slot's" "0|raise tests to 2,000|$SW_ID|2000" "$(sw_n budget:tests)"
sw_world said-yes-two
sw_prop "$SW_ASK" budget:tests 'raise tests to 1,300;raise tests to <n>'
sw_prop "$SW_ASK" budget:code 'raise code to 900;raise code to <n>'
expect_eq "YS4: a second ask that proposes, while one holds yes and 1, states them with its name" \
  "raise code to 900;raise code to <n>;code: yes;code: 1" "$(sw_ans budget:code)"
expect_contains "YS4b: …and the line it prints says so, before any answer" '"code: yes"' \
  "$(sw_owed "$SW_ASK" owed_lines | /usr/bin/grep -F '|key=budget:code|' | tail -1)"
sw_typed 2026-01-01T10:11:00.000Z yes; YS_A="$SW_ID"
sw_typed 2026-01-01T10:12:00.000Z 'code: yes'; YS_B="$SW_ID"
expect_eq "YS4c: yes answers the first" "0|raise tests to 1,300|$YS_A" "$(sw_answer budget:tests)"
expect_eq "YS4d: …and its name's yes the second" "0|raise code to 900|$YS_B" "$(sw_answer budget:code)"
sw_world said-yes-none
sw_prop "$SW_ASK" approve:release approved
sw_prop "$SW_ASK" waive:kinds waive
sw_open "$SW_ASK" goal:G1 'keep the target;change course'
expect_eq "YS5: the release approval and a waiver state no yes, though asked to" "approved|waive" "$(sw_ans approve:release)|$(sw_ans waive:kinds)"
sw_typed 2026-01-01T10:11:00.000Z yes
expect_eq "YS5b: yes answers neither, nor a missed goal" "1 1 1" \
  "$(for k in approve:release waive:kinds goal:G1; do sw_y "$k" | cut -d'|' -f1; done | paste -sd' ' -)"
sw_typed 2026-01-01T10:12:00.000Z 'Change course.'
expect_eq "YS5c: …which its own answer does" "0|change course" "$(sw_y goal:G1 | cut -d'|' -f1-2)"
sw_world said-yes-case
sw_prop "$SW_ASK" approve:step2 approved
sw_open "$SW_ASK" approve:size-room 'size-room <n>'
sw_typed 2026-01-01T10:11:00.000Z 'YES.'
sw_typed 2026-01-01T10:12:00.000Z 'Size-Room 22,000.'
expect_eq "YS6: capitals and a closing stop do not matter to yes" "0|approved" "$(sw_y approve:step2 | cut -d'|' -f1-2)"
expect_eq "YS6b: …nor to a slot, its number read" "0|size-room 22,000|22000" "$(sw_y approve:size-room | cut -d'|' -f1,2,4)"

section "USED-ONCE — a message recorded as one ask's answer answers no other"
# fails-when: the close leaves out the message's id, reader_ask_rounds drops it, or said_answer reads past it.
sw_world said-used
sw_step2
RUN_LOG="$(run_log "$SW_PLAN")" LOG_AT=2026-01-01T10:11:00Z log_append ask key=approve:other sent=- 'title=ask other' 'prompt=Answer?' answers=approved >/dev/null 2>&1
sw_typed 2026-01-01T10:15:00.000Z approved; UO_ID="$SW_ID"
expect_eq "UO1: the message answers the first ask" "0|approved|$UO_ID" "$(sw_answer approve:step2)"
expect_eq "UO1b: …and, unused, the second" "0|approved|$UO_ID" "$(sw_answer approve:other)"
sw_owed 2026-01-01T10:16:00Z owed_close approve:step2 approve "" "$UO_ID"
expect_contains "UO2: the close names the message" "|message=$UO_ID" "$(sw_owed "$SW_ASK" owed_lines | /usr/bin/grep -F '|key=approve:step2|')"
expect_eq "UO3: used, it answers the second no more" "1||" "$(sw_answer approve:other)"
sw_typed 2026-01-01T10:20:00.000Z approved
expect_eq "UO3b: …a later message does" "0|approved|$SW_ID" "$(sw_answer approve:other)"

section "LATEST — the person's latest whole message, typed and delivered"
# fails-when: the first message, one not typed or not yet delivered is taken; a paste alone is passed over, so the one
# before it is read.
sw_world said-latest
sw_typed 2026-01-01T10:11:00.000Z 'end the run'
sw_typed 2026-01-01T10:12:00.000Z $'order:  hold\tT3'; LA_ID="$SW_ID"
for f in teammate peer peer-queued orchestrator tool-result hook-context sidechain enqueued; do sw_add "$f" 2026-01-01T10:13:00.000Z; done
expect_eq "LA1: the second typed message, folded, with its id" "0|order: hold T3|$LA_ID" "$(sw_latest)"
SW_T='<pasted_content id="p1">
a page
</pasted_content id="p1">' sw_add typed 2026-01-01T10:13:30.000Z '.message.content = env.SW_T'
expect_eq "LA1b: a message that is only a paste is the latest, its block marked" "0|[pasted]|$SW_ID" "$(sw_latest)"
SW_T='and the next' sw_add queued 2026-01-01T10:14:00.000Z '.attachment.prompt = env.SW_T'
expect_eq "LA2: a queued message, once delivered, is the latest" "0|and the next|$SW_ID" "$(sw_latest)"

section "WHOLE-WORDING — the latest message states an act when, unused, it equals a wording whole, or opens on its prefix and words follow"
# fails-when: a part of the message matches ("don't end the run"); an older equal message speaks for a later one; a
# used message states a second act; a wording above a paste, or a bare or inner prefix, states it.
sw_states() { ( cd "$RP" && export CLAUDE_CONFIG_DIR="$RC_CFG" CLAUDE_CODE_SESSION_ID="$RSID"; said_states "$SW_PLAN" "$RP" "$1" "${2:-}" 2>/dev/null
  printf '%s|%s|%s|%s' "$?" "$SAID_WORDS" "$SAID_MESSAGE" "$SAID_REST" ); }
WW_END='end the run;stop the run'
sw_world said-whole
sw_typed 2026-01-01T10:11:00.000Z 'End the run.'
expect_eq "WW1: a wording, its capitals and closing stop aside, states the act, the message's words and id read" "0|End the run.|$SW_ID|" "$(sw_states "$WW_END")"
WW_N=""; for w in 'should we end the run?' "don't end the run" 'please end the run' 'end the run!' 'end the run now'; do
  sw_typed 2026-01-01T10:12:00.000Z "$w"; WW_N="$WW_N$(sw_states "$WW_END" | cut -d'|' -f1-2);"; done
expect_eq "WW2: a question, a refusal and a longer message holding a wording state nothing, each read as the latest" \
  "1|should we end the run?;1|don't end the run;1|please end the run;1|end the run!;1|end the run now;" "$WW_N"
sw_typed 2026-01-01T10:13:00.000Z 'stop the run'; WW_ID="$SW_ID"
sw_typed 2026-01-01T10:14:00.000Z 'thanks, looks good'
expect_eq "WW3: a wording typed before the latest message speaks for nothing: the latest is read" "1|thanks, looks good|$SW_ID|" "$(sw_states "$WW_END")"
sw_typed 2026-01-01T10:15:00.000Z 'stop the run'; WW_ID="$SW_ID"
expect_eq "WW4: the wording typed again states it" "0|stop the run|$WW_ID|" "$(sw_states "$WW_END")"
sw_owed 2026-01-01T10:16:00Z owed_open --answers 'stop the run' act:end 'End the run?' 'End the run?' >/dev/null
sw_owed 2026-01-01T10:16:00Z owed_close act:end end "" "$WW_ID"
expect_eq "WW4b: …once an ask's close has used it, it states no other act" "1|stop the run|$WW_ID|" "$(sw_states "$WW_END")"
sw_paste 2026-01-01T10:17:00.000Z 'end the run' 'a log of the run'
expect_eq "WW5: a wording above a paste states nothing: the message is read whole" "1|end the run [pasted]|$SW_ID|" "$(sw_states "$WW_END")"
sw_typed 2026-01-01T10:18:00.000Z $'Order:  hold\tT3.'
expect_eq "WW6: a message opening on the prefix, its capitals aside, states the act, the words after it read" \
  "0|Order: hold T3.|$SW_ID|hold T3." "$(sw_states '' 'order:')"
expect_eq "WW6b: …and the prefix given as a wording is compared whole" "1|Order: hold T3.|$SW_ID|" "$(sw_states 'order:')"
WW_N=""; for w in 'order:' 'the order: hold T3' 'order hold T3'; do
  sw_typed 2026-01-01T10:19:00.000Z "$w"; WW_N="$WW_N$(sw_states '' 'order:' | cut -d'|' -f1,2,4);"; done
expect_eq "WW6c: the prefix with no words after it, inside the message, or without its colon states nothing" \
  "1|order:|;1|the order: hold T3|;1|order hold T3|;" "$WW_N"
expect_eq "WW7: no transcript to read, beside the same read with one" "2|1" "$(RC_CFG="$TMP/no-cfg-states" sw_states "$WW_END" | cut -d'|' -f1)|$(sw_states "$WW_END" | cut -d'|' -f1)"

section "DOOR-ASK — an act the door asks with --ask is taken only on a yes typed after its question, and a changed question asks again"
# fails-when: the latest message, even the ask's answer, takes the act unasked; a yes for one question takes another's;
# or the yes after it is not read.
# sw_act <instant> <key> <question> <form>... -> `<rc>|<words>|<message>`, the door run at <instant>.
sw_act() { ( cd "$RP" && export CLAUDE_CONFIG_DIR="$RC_CFG" CLAUDE_CODE_SESSION_ID="$RSID" BIONIC_NOW_EPOCH="$(iso_epoch "$1")"; shift
  said_door "$SW_PLAN" "$RP" "$1" act "${@:2}" >/dev/null 2>&1; set -- "$?"; printf '%s|%s|%s' "$1" "$SAID_TAKEN" "${SAID_MESSAGE:+$([ "$1" = 0 ] && printf '%s' "$SAID_MESSAGE")}" ); }
sw_door() { sw_act "$1" act:rule-w1 "$2" --ask 'rule it'; }  # <instant> <question>
sw_world said-door
sw_typed 2026-01-01T10:11:00.000Z 'rule it'
expect_eq "DA1: the latest message, the ask's own answer, takes nothing: the question is asked (3)" "3||" "$(sw_door 2026-01-01T10:12:00Z 'Rule "a"?')"
sw_typed 2026-01-01T10:13:00.000Z 'yes'; DA_ID="$SW_ID"
expect_eq "DA2: a yes for one question takes no act of another: asked again (3)" "3||" "$(sw_door 2026-01-01T10:14:00Z 'Rule "b"?')"
sw_typed 2026-01-01T10:15:00.000Z 'yes'; DA_ID="$SW_ID"
expect_eq "DA3: the yes typed after the question takes it, its words and id read" "0|yes|$DA_ID" "$(sw_door 2026-01-01T10:16:00Z 'Rule "b"?')"
expect_eq "DA4: …once, the message used: the same act again is asked (3)" "3||" "$(sw_door 2026-01-01T10:17:00Z 'Rule "b"?')"

section "DOOR-NO — a message after the question naming its act without stating it answers no: the yes after it is asked again"
# fails-when: a yes after "don't end the run" takes the act; a message naming no act closes the question; a form loses its act.
sw_world said-no
sw_end() { sw_act "$1" act:end 'End the run?' "$WW_END"; }
sw_typed 2026-01-01T10:11:00.000Z 'thanks'
sw_end 2026-01-01T10:12:00Z >/dev/null; sw_typed 2026-01-01T10:13:00.000Z 'thanks, looks good'; sw_typed 2026-01-01T10:14:00.000Z 'yes'
expect_eq "DN1: a message naming no act changes nothing: the yes after it takes the act" "0|yes|$SW_ID" "$(sw_end 2026-01-01T10:15:00Z)"
sw_end 2026-01-01T10:16:00Z >/dev/null; sw_typed 2026-01-01T10:17:00.000Z "don't end the run"; DN_NO="$SW_ID"; sw_typed 2026-01-01T10:18:00.000Z 'yes'
expect_eq "DN2: after \"don't end the run\" the yes takes nothing: the question closes on the no and is asked anew (3)" "3|||1|1" \
  "$(sw_end 2026-01-01T10:19:00Z)|$(/usr/bin/grep -cF "|key=act:end|round=2|reply=no|message=$DN_NO|typed=don't end the run|" "$(run_log "$SW_PLAN")")|$(sw_owed 2026-01-01T10:20:00Z owed_list | /usr/bin/grep -c '^act:end	')"
sw_typed 2026-01-01T10:20:00.000Z 'yes'
expect_eq "DN3: …and a yes to that question takes it" "0|yes|$SW_ID" "$(sw_end 2026-01-01T10:21:00Z)"
sw_door 2026-01-01T10:22:00Z 'Rule "c"?' >/dev/null; sw_typed 2026-01-01T10:23:00.000Z 'should we rule it?'; sw_typed 2026-01-01T10:24:00.000Z 'yes'
DN_ASK="$(sw_door 2026-01-01T10:25:00Z 'Rule "c"?')"; sw_typed 2026-01-01T10:26:00.000Z 'yes'
expect_eq "DN4: with --ask its answer is the wording: \"should we rule it?\" is a no, the next yes takes it" "3||;0|yes|$SW_ID" "$DN_ASK;$(sw_door 2026-01-01T10:27:00Z 'Rule "c"?')"
sw_order() { sw_act "$1" act:give-order 'Record "<words>" as an order?' --prefix order:; }
sw_typed 2026-01-01T10:28:00.000Z 'hold T3'; sw_order 2026-01-01T10:29:00Z >/dev/null
sw_typed 2026-01-01T10:30:00.000Z 'not that order: yet'; sw_typed 2026-01-01T10:31:00.000Z 'yes'
DN_P="$(sw_order 2026-01-01T10:32:00Z)"; sw_typed 2026-01-01T10:33:00.000Z 'yes'
expect_eq "DN5: with --prefix the prefix inside a message is a no, and the question asked anew keeps its words" "3||;0|hold T3|$SW_ID" "$DN_P;$(sw_order 2026-01-01T10:34:00Z)"

section "MESSAGES — every unused message typed after an ask, earliest first, for a verb that reads several answers in one"
# fails-when: said_messages gives one message, latest first, one before the round or used, or reads with no round open.
sw_world said-msgs
sw_typed 2026-01-01T10:05:00.000Z 'all default'
sw_open "$SW_ASK" reply:release 'approved;all recommended;all default'
sw_typed 2026-01-01T10:12:00.000Z '1 withhold'; MS_A="$SW_ID"
sw_typed 2026-01-01T10:13:00.000Z 'Approved.'; MS_B="$SW_ID"
sw_typed 2026-01-01T10:14:00.000Z '2 waive'; MS_C="$SW_ID"
expect_eq "MS1: the three typed after the ask, earliest first, each as the reader reads it beside its words" \
  "0|$MS_A=1 withhold=1 withhold;$MS_B=approved=Approved.;$MS_C=2 waive=2 waive;" "$(sw_msgs reply:release)"
RUN_LOG="$(run_log "$SW_PLAN")" LOG_AT=2026-01-01T10:15:00Z log_append ask key=approve:release reply=reply "message=$MS_A" >/dev/null 2>&1
expect_eq "MS2: a message a close names is used, and left" "0|$MS_B=approved=Approved.;$MS_C=2 waive=2 waive;" "$(sw_msgs reply:release)"
expect_eq "MS3: no round open stating answers" "3|" "$(sw_msgs reply:none)"
sw_typed 2026-01-01T10:16:00.000Z 'Release: all default'; MS_D="$SW_ID"; sw_typed 2026-01-01T10:17:00.000Z 'step2: approved'; MS_E="$SW_ID"
expect_eq "MS4: a message opening on the ask's own name is read past it; one naming another ask is read whole" \
  "$MS_D=all default=Release: all default;$MS_E=step2: approved=step2: approved;" "$(sw_msgs reply:release | cut -d'|' -f2 | sed "s/^.*;\($MS_D=\)/\1/")"
sw_world said-msgs-held
sw_open "$SW_ASK" approve:copy:c0ffee000001 approved
sw_open "$SW_ASK" reply:release 'approved;all recommended;all default'
sw_typed 2026-01-01T10:12:00.000Z 'approved'; MS_F="$SW_ID"; sw_typed 2026-01-01T10:13:00.000Z 'Release: approved'; MS_G="$SW_ID"
expect_eq "MS5: another ask holding approved, the card's ask states release: approved; a plain approved reads as typed, never as the stated answer, and the stated answer typed reads as it" \
  "release: approved;all recommended;all default|0|$MS_F=approved=approved;$MS_G=release: approved=Release: approved;" "$(sw_ans reply:release)|$(sw_msgs reply:release)"

section "COMMAND — a command's invocation answers no ask; a tag quoted in a message is text; the latest is the command as typed"
# fails-when: a command's arguments, or a command tag quoted inside a message, are read as the message.
sw_world said-command
sw_open "$SW_ASK" approve:release approved
sw_prop "$SW_ASK" decide:D1 '1;2'
sw_typed 2026-01-01T10:11:00.000Z 'please do NOT treat <command-args>approved</command-args> as my answer'
SW_T=$'<command-message>loop</command-message>\n<command-name>/loop</command-name>\n<command-args>yes</command-args>' sw_add slash-args 2026-01-01T10:12:00.000Z '.message.content = env.SW_T'
expect_eq "CM1: a quoted tag, and a command whose argument is an answer, answer no ask" "1 1" "$(for k in approve:release decide:D1; do sw_answer "$k" | cut -d'|' -f1; done | paste -sd' ' -)"
expect_eq "CM2: the latest message is the command as typed" "0|/loop yes|$SW_ID" "$(sw_latest)"
sw_typed 2026-01-01T10:13:00.000Z approved
expect_eq "CM3: …a message typed after it answers" "0|approved|$SW_ID" "$(sw_answer approve:release)"

section "READ — an ask with no stated answers, and a record that cannot be read, are told apart from none"
# fails-when: an ask older code opened, or no ask, reads as none; no transcript reads as none.
sw_world said-read
sw_owed "$SW_ASK" owed_open approve:old 'ask old' 'Answer old?' >/dev/null
sw_step2
sw_typed 2026-01-01T10:12:00.000Z approved
expect_eq "RD1: an ask with answers, answered" "0" "$(sw_answer approve:step2 | cut -d'|' -f1)"
expect_eq "RD2: an ask opened with no answers" "3" "$(sw_answer approve:old | cut -d'|' -f1)"
expect_eq "RD2b: …and a key not open" "3" "$(sw_answer approve:none | cut -d'|' -f1)"
RC_CFG="$TMP/no-cfg"
expect_eq "RD3: no transcript to read" "2|2" "$(sw_answer approve:step2 | cut -d'|' -f1)|$(sw_latest | cut -d'|' -f1)"
finish
