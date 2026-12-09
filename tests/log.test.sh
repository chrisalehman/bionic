#!/bin/bash
# tests/log.test.sh — payload/scripts/lib/log.sh, the one appender of a run's log.
#   §SHAPE   a line matches the shape and reads back by field name; no type, a bare word, a `|` in a
#            value and a caller's own `at=` are refused; LOG_AT stamps the line when in the shape, is refused
#            when not, and only the files its list names set it, each for its reason.
#   §CONTROL each control byte but LF and CR (0x01-0x1F, 0x7F) in a value is appended as a space; LF and CR are refused.
#   §LOAD    a shell already holding the field reader and the tree library still gets the landing library from log.sh.
#   §TYPES   a hyphenated type no list holds and a retired word are refused; each listed type is accepted, and the
#            list holds those it drives and no more.
#   §COPY    each line goes to the tool's copy and the log; a log cut short or altered is restored by one read, with
#            one `what=log-mend` line and its added line kept aside; an open run found with no copy is copied as found
#            once, with one `what=copy` line; a closed run, a dry call and a log no plan names are not; an epic's log and
#            a tree's link find their plan; racing appends leave the log the copy's.
#   §EDGE    a read compares from the last line found the same; an earlier same-size rewrite waits for a start or rebuild.
#   §RUN-LOG run_log prints the log's address as reader_log names it, for a plan under plans/ and one under incidents/,
#            and prints nothing and returns 1 for no plan.
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/log.sh"
. "${BIONIC_SCRIPTS_DIR}/tests/lib/run-log.sh"

export RUN_LOG; RUN_LOG="$(mktemp -d)/record/w/run.log"
refused() {
  local before; before="$(cat "$RUN_LOG")"; local l="$1"; shift
  log_append "$@" 2>/dev/null; expect_eq "$l: exit 2" 2 "$?"
  expect_eq "$l: file unchanged" "$before" "$(cat "$RUN_LOG")"
}

section "SHAPE"
log_append ready row=T6 name=w50-T6; expect_eq "a valid call exits 0" 0 "$?"
log_append step n=4 by=me; line="$(tail -n 1 "$RUN_LOG")"
expect_regex "the line is run/v1, ev, fields, at as UTC seconds" \
  '^run/v1\|ev=step\|n=4\|by=me\|at=[0-9]{4}(-[0-9]{2}){2}T[0-9]{2}(:[0-9]{2}){2}Z$' "$line"
expect_eq "a field reads back by name" "me" "$(line_value "$line" by)"
refused "no event type"
refused "a bare word" step n
refused "a value with a bar" step "why=a|b"
refused "a key that sets at" step at=1
LOG_AT=2026-10-06T11:48:01Z log_append ask key=a:b
expect_eq "a caller's instant in the log's shape stamps the line" "2026-10-06T11:48:01Z" "$(line_value "$(tail -n 1 "$RUN_LOG")" at)"
LOG_AT=2026-10-06T11:48Z refused "a caller's instant off the log's shape" ask key=a:b
LA_WHO="hooks/poker/proof.sh:the approval of the plan and its asks close at one instant
payload/scripts/close-out.sh:the delivery is restated with the archive line at its own second, so every reader of it reads one instant
payload/scripts/lib/owed.sh:the asks library stamps a round of an ask at the instant it was raised"
expect_eq "no file hands the appender an instant but those the list names, each for its reason" "$(printf '%s\n' "$LA_WHO" | cut -d: -f1 | paste -sd' ' -)" "$(cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -rl 'LOG_AT=' payload hooks | LC_ALL=C sort | paste -sd' ' -)"

section "CONTROL"
# A control byte in a value is written as a space, so a typed word never splits the kept state (0x1E is its record
# separator). Every byte 0x01-0x1F but LF and CR, and 0x7F, is proved by itself; LF and CR keep the refusal.
# fails-when: one byte of the 33 passes through, is refused, or the fold reaches a byte beside it.
CT_BAD=0; CT_N=0
for CT_C in 1 2 3 4 5 6 7 8 9 11 12 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 127; do
  CT_B="$(printf "$(printf '\\%03o' "$CT_C")")"
  CT_BEFORE="$(wc -l < "$RUN_LOG" | tr -d ' ')"
  log_append step "why=a${CT_B}b" 2>/dev/null; CT_RC=$?
  CT_AFTER="$(wc -l < "$RUN_LOG" | tr -d ' ')"
  CT_LINE="$(tail -n 1 "$RUN_LOG")"
  CT_N=$((CT_N + 1))
  if [ "$CT_RC" != 0 ] || [ "$CT_AFTER" != "$((CT_BEFORE + 1))" ] || [ "${CT_LINE#*|why=a b|}" = "$CT_LINE" ]; then
    CT_BAD=$((CT_BAD + 1)); printf '  byte %d: rc=%s lines %s->%s\n' "$CT_C" "$CT_RC" "$CT_BEFORE" "$CT_AFTER"
  fi
done
expect_eq "CT-1 each of the 30 bytes 0x01-0x1F but LF and CR, and 0x7F, is appended, rc 0, as a space, one line more (bytes failing)" "30|0" "$CT_N|$CT_BAD"
log_append step "why=a${CT_B}b|x" 2>/dev/null; expect_eq "CT-2 a value holding a control byte and a bar is still refused" 2 "$?"
refused "CT-3 a line feed in a value" step $'why=a\nb'
refused "CT-4 a carriage return in a value" step $'why=a\rb'
log_append step "why=a$(printf '\036')b" 2>/dev/null
CT_LINE="$(tail -n 1 "$RUN_LOG")"
expect_eq "CT-5 0x1E leaves the line whole: one field, no byte of it left" "a b|0" "$(line_value "$CT_LINE" why)|$(printf '%s' "$CT_LINE" | /usr/bin/grep -c "$(printf '\036')")"

section "LOAD"
# Each library log.sh loads is asked for by a function it defines, so a shell already holding some still gets the rest.
LD_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
LD_OUT="$(bash -c '. "$1/worktree.sh"; declare -F line_value _wt_proofs_put; . "$1/log.sh"; declare -F _line_now' _ "$LD_LIB" 2>&1)"
expect_contains "a shell holding the field reader before log.sh holds it still" "line_value" "$LD_OUT"
expect_contains "…and the tree library" "_wt_proofs_put" "$LD_OUT"
expect_contains "…and log.sh still brings the landing library's clock" "_line_now" "$LD_OUT"

section "TYPES"
refused "a hyphenated type no list holds" plant-type row=T1
for t in settled batch drain carry; do refused "$t, a retired type" "$t" row=T1; done
refused "a type holding a space" "ready step" row=T1
for t in ready candidate verdict published returned stalled standing admitted void run walk step \
  approval proof finding waiver decision order bind handoff dispatch tree born unborn ask stop debt \
  abandon cancel hand drop ruling trigger instruct width room overrun check raise held opinion; do
  log_append "$t" k=v 2>/dev/null; rc=$?; n=$((${n:-0} + 1)); expect_eq "$t is accepted" 0 "$rc"
done
# shellcheck disable=SC2086
set -- $LOG_TYPES
expect_true "types were driven" test "$n" -gt 0
expect_eq "the list is closed at the types driven: the copy adds no type" "$#" "$n"

section "COPY"
# fails-when: the mend's rewrite of the log is not moved into place, so a log cut short or altered stays as it is.
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/reader.sh"
SWT="$(cd "$(mktemp -d)" && pwd -P)"; SW="$SWT/r"; mkdir -p "$SW"
export GIT_CEILING_DIRECTORIES="$SWT"
git -C "$SW" init -q && git -C "$SW" commit -q --allow-empty -m seed
D="$SW/.bionic/docs"; mkdir -p "$D/plans/e" "$D/record/w"
WP="$D/plans/e/w.plan.md"; printf '# plan\n' > "$WP"; WL="$(run_log "$WP")"; SH="$SW/.git/bionic-seal"
STEP4='run/v1|ev=step|n=4|at=2026-11-01T00:00:00Z'
copy_of() { ls "$SH"/w.*.log 2>/dev/null; }
fresh() { log_copy_drop "$WP"; printf '# plan\n' > "$WP"; rm -f "$WL" "$WL.hand"; RUN_LOG="$WL" log_append step n=4; }
found() { log_copy_drop "$WP"; printf '# plan\n' > "$WP"; rm -f "$WL.hand"; printf '%s\n' "$1" > "$WL"; }
hands() { /usr/bin/grep -c "^run/v1|ev=hand|what=$2|" "$1"; }
same() { cmp -s "$WL" "$(copy_of)" && echo same || echo differs; }

fresh; RUN_LOG="$WL" log_append dispatch row=T1; rc=$?
expect_status "an append to a run's log exits 0" 0 "$rc"
expect_regex "and lands as written" '^run/v1\|ev=dispatch\|row=T1\|at=' "$(tail -n 1 "$WL")"
expect_nonempty "the tool's copy stands in the common git directory's home" "$(copy_of)"
expect_eq "and holds the log byte for byte" same "$(same)"
CP_F="$(copy_of)"; expect_eq "its record names the plan and the log" "copy/v1|plan=$WP|log=$WL" "$(paste -sd'|' - < "${CP_F%.log}.copy")"
expect_eq "a new run's copy is made with no hand line" 0 "$(hands "$WL" copy)"

fresh; for i in 1 2 3 4 5 6 7 8 9 10; do RUN_LOG="$WL" log_append dispatch "row=R$i"; done
truncate -s -100 "$WL"; expect_eq "a log cut short differs from its copy" differs "$(same)"
CP_EV="$(reader_events "$WP")"
expect_eq "one read restores it from the copy" same "$(same)"
expect_contains "and the read is of the whole log" 'row=R10|' "$CP_EV"
expect_eq "with one line that says so" 1 "$(hands "$WL" log-mend)"
expect_regex "naming what was missing" '\|what=log-mend\|added=0\|missing=[12]\|why=[^|]+\|at=' "$(/usr/bin/grep '|what=log-mend|' "$WL")"
expect_eq "and no ask" 0 "$(/usr/bin/grep -c '|ev=ask|' "$WL")"
reader_events "$WP" >/dev/null
expect_eq "a second read finds nothing to mend" 1 "$(hands "$WL" log-mend)"

fresh; for i in 1 2 3; do RUN_LOG="$WL" log_append dispatch "row=R$i"; done
sed -i '' 's/row=R2/row=R9/' "$WL"; expect_eq "a log with one byte altered differs" differs "$(same)"
reader_events "$WP" >/dev/null
expect_eq "one read restores it" "same|0" "$(same)|$(/usr/bin/grep -c 'row=R9' "$WL")"
expect_regex "and says one line was added and one is missing" '\|what=log-mend\|added=1\|missing=1\|' "$(/usr/bin/grep '|what=log-mend|' "$WL")"
expect_contains "the altered line is kept beside the log" 'row=R9|' "$(cat "$WL.hand" 2>/dev/null)"

found "$STEP4"
RUN_LOG="$WL" log_append dispatch row=T5; rc=$?
expect_status "an open run found with no copy takes its append" 0 "$rc"
expect_eq "and its copy is made from the log as found" same "$(same)"
expect_regex "the making is logged as a hand act, ahead of the caller's line" \
  '^run/v1\|ev=hand\|what=copy\|why=[^|]+\|at=' "$(tail -n 2 "$WL" | head -n 1)"
expect_regex "and the caller's line is last" 'row=T5\|' "$(tail -n 1 "$WL")"
RUN_LOG="$WL" log_append dispatch row=T6
expect_eq "a run's copy is made as found once" 1 "$(hands "$WL" copy)"

found "$STEP4"; printf 'run/v1|ev=abandon|at=2026-11-01T00:00:01Z\n' >> "$WL"
RUN_LOG="$WL" log_append dispatch row=T7
expect_regex "an append to an abandoned run with no copy lands" 'row=T7\|' "$(tail -n 1 "$WL")"
expect_eq "and no copy is made, nor logged" "|0" "$(copy_of)|$(hands "$WL" copy)"

found "$STEP4"
BIONIC_DRY_STEP=5 RUN_LOG="$WL" log_append dispatch row=T8
expect_regex "an append under a dry call lands" 'row=T8\|' "$(tail -n 1 "$WL")"
expect_eq "but a dry call makes no copy" "" "$(copy_of)"

mkdir -p "$D/record/orphan"; OL="$D/record/orphan/run.log"
RUN_LOG="$OL" log_append dispatch row=T10
expect_regex "a log no plan names takes the append" 'row=T10\|' "$(tail -n 1 "$OL")"
expect_eq "and has no copy" "" "$(ls "$SH"/orphan.*.log 2>/dev/null)"

EP="$D/plans/epic-9/epic.plan.md"; mkdir -p "${EP%/*}"; printf '# epic\n' > "$EP"
EL="$(run_log "$EP")"; mkdir -p "${EL%/*}"
RUN_LOG="$EL" log_append step n=4
expect_eq "an epic's log is joined to its plan by the folder, and copied" "$EL" "$(log_copy_of "$EP" && printf '%s' "$LOG_COPY_LOG")"

git -C "$SW" worktree add -q "$SW/tree" 2>/dev/null; ln -s "$SW/.bionic" "$SW/tree/.bionic"
fresh
RUN_LOG="$SW/tree/.bionic/docs/record/w/run.log" log_append dispatch row=T12
expect_regex "an append through a tree's linked state folder lands in the one log" 'row=T12\|' "$(tail -n 1 "$WL")"
expect_eq "and in the one copy" "same|1" "$(same)|$(ls "$SH"/w.*.log | wc -l | tr -d ' ')"

fresh
for i in 1 2 3 4 5 6 7 8; do RUN_LOG="$WL" log_append dispatch "row=R$i" & done
wait
reader_events "$WP" >/dev/null
expect_eq "eight appends racing all land, and a read finds the log the copy's" "9|same|0" \
  "$(wc -l < "$WL" | tr -d ' ')|$(same)|$(hands "$WL" log-mend)"

section "EDGE"
# fails-when: a read compares the copy whole, skips the edge line, or no whole comparison runs at a start or a rebuild.
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/present.sh"
CT="$SWT/count"; PS="$(copy_of)"; PS="${PS%.log}.present"
grow() { local i; for i in "$@"; do RUN_LOG="$WL" log_append dispatch "row=R$i"; done; }
r3() { fresh; grow 1 2 3; reader_events "$WP" >/dev/null; }
st() { printf '%s|%s|%s' "$(same)" "$(/usr/bin/grep -c "row=$1" "$WL")" "$(hands "$WL" log-mend)"; }
tb() { tail -n "$1" "$WL" | wc -c | tr -d ' '; }
counted() { : > "$CT"; BIONIC_COUNT="$CT" "$@" >/dev/null; grep "^bytes [_p]" "$CT"; }
fresh; grow 1 2 3 4 5 6 7 8 9 10; reader_events "$WP" >/dev/null; grow 11 12 13; EB=$(( 2 * $(tb 4) ))
expect_eq "E1 a log grown by 3 lines is compared from its edge line on, never whole" "bytes _log_edge $EB" "$(counted reader_events "$WP")"
expect_eq "E1-1 …the next read, the last line alone" "bytes _log_edge $(( 2 * $(tb 1) ))" "$(counted reader_events "$WP")"
expect_match "E1-2 a plant whose freshness is a whole read reads both whole" "*bytes _log_same *" "$( _log_edge() { return 2; }; counted reader_events "$WP")"
r3; sed -i '' 's/row=R3/row=R9/' "$WL"; expect_eq "E2 control: the edge line rewritten" "differs|1|0" "$(st R9)"
reader_events "$WP" >/dev/null; expect_eq "E2 …is found by the next read, restored and said" "same|0|1" "$(st R9)"
r3; sed -i '' 's/row=R2/row=R8/' "$WL"; reader_events "$WP" >/dev/null
expect_eq "E3 a same-size rewrite before the edge is left by the next read" "differs|1|0" "$(st R8)"
printf '{"cwd":"%s"}' "$SW" | (cd "$SW" && CLAUDE_PROJECT_DIR="$SW" HOME="$SWT/home" bash "$BIONIC_HOOKS_DIR/session-start.sh" >/dev/null 2>&1)
expect_eq "E4 …and found at the session's start, restored and said" "same|0|1" "$(st R8)"
fresh; grow 1 2 3; rm -f "$PS"; present_at "$WP"; expect_eq "E5 control: the kept state is built" "$PS" "$PRESENT_FILE"
sed -i '' 's/row=R2/row=R8/' "$WL"; present_at "$WP"; expect_eq "E5 a fresh read of the kept state leaves it too" "differs|1|0" "$(st R8)"
rm -f "$PS"; present_at "$WP"; expect_eq "E6 …a rebuild finds it, restored and said" "same|0|1" "$(st R8)"
present_at "$WP"; grow 21 22
expect_eq "E7 a grown log through the kept state: one comparison from the edge, the module taking its bytes" \
  "bytes _log_edge $(( 2 * $(tb 3) ))"$'\n'"bytes present_at $(tb 3)" "$(counted present_at "$WP")"
# A long gap since the edge: the cut is by position, so 1.5 MB appended to the log and the copy with no edge moved costs a
# short gap's time, under a cap on processor time (a clock cannot fail it on a loaded machine; a killed child reads 137 or 152).
# fails-when: the two files' new bytes are cut apart by searching the text for the second header, so a long gap spins, or a
# line of the new bytes that reads like that header moves the cut.
LG_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/log.sh"; LG_GAP="$SWT/gap"; LG_SH5=""
for b in /opt/homebrew/bin/bash /usr/local/bin/bash /usr/bin/bash; do
  [ -x "$b" ] && "$b" -c '[ "${BASH_VERSINFO[0]}${BASH_VERSINFO[1]}" -ge 50 ]' 2>/dev/null && { LG_SH5="$b"; break; }
done
awk 'BEGIN { for (i = 1; i <= 30000; i++) printf "run/v1|ev=dispatch|row=R%06d|at=2026-11-01T00:00:00Z\n", i }' > "$LG_GAP"
lg_world() {  # <gap file> -> the log and its copy hold the same bytes, the gap appended to both after the edge was kept
  fresh; grow 1 2 3; reader_events "$WP" >/dev/null; LG_C="$(copy_of)"; cat "$1" >> "$WL"; cat "$1" >> "$LG_C"
}
lg_mend() {  # <bash> <seconds of processor time> -> "<log_mend's answer>" of one call in a child shell under that limit, its byte lines in $CT
  : > "$CT"; ( ulimit -t "$2"; BIONIC_COUNT="$CT" "$1" -c '. "$1" && log_mend "$2"; printf "%s" "$?"' _ "$LG_LIB" "$WL" 2>/dev/null )
}
lg_last() { echo $(( $(wc -c < "$WL") - $(tail -n 1 "$WL" | wc -c) )); }
for LG_B in /bin/bash "$LG_SH5"; do
  expect_nonempty "LG0 a bash is on this machine to run the rows below (${LG_B:-none})" "$LG_B"
  lg_world "$LG_GAP"
  expect_eq "LG1 1.5 MB appended to the log and its copy, no edge moved: one mend call answers 0 within 20 s of processor time ($LG_B)" "0" "$(lg_mend "$LG_B" 20)"
  expect_eq "LG2 …by the edge, never whole" "_log_edge" "$(awk '$1 == "bytes" { print $2 }' "$CT" | sort -u | paste -sd' ' -)"
  expect_eq "LG3 …and the edge file holds the start of the log's last line" "$(lg_last)" "$(cat "$LG_C.edge" 2>/dev/null)"
  lg_mend "$LG_B" 20 >/dev/null
  expect_eq "LG4 …the next call compares the last line alone" "bytes _log_edge $(( 2 * $(tb 1) ))" "$(grep '^bytes _log_edge' "$CT")"

  lg_world "$LG_GAP"; printf 'X' | dd of="$LG_C" bs=1 seek=$(( $(wc -c < "$LG_C") - 700000 )) conv=notrunc 2>/dev/null
  expect_eq "LG5 one byte of the copy changed inside the long gap: found, the log made the copy's, said once ($LG_B)" "0|same|1" \
    "$(lg_mend "$LG_B" 20)|$(same)|$(hands "$WL" log-mend)"
  lg_world "$LG_GAP"; LG_N=$(( $(wc -c < "$LG_C") - 700000 ))
  { head -c "$LG_N" "$LG_C"; printf 'X'; tail -c +"$((LG_N + 1))" "$LG_C"; } > "$SWT/ins" && cat "$SWT/ins" > "$LG_C"
  expect_eq "LG6 one byte added to the copy inside the long gap: found, the log made the copy's, said once ($LG_B)" "0|same|1" \
    "$(lg_mend "$LG_B" 20)|$(same)|$(hands "$WL" log-mend)"
done

# New bytes holding a line that reads like the second header: the cut is where the lengths put it.
# fails-when: the cut is where the text's last header-like line is, so both files' halves differ and the edge is not renewed.
lg_world /dev/null; LG_Q="$(cat "$LG_C.edge")"
printf 'run/v1|ev=dispatch|row=R7|at=2026-11-01T00:00:00Z\n==> %s <==\nrun/v1|ev=dispatch|row=R8|at=2026-11-01T00:00:00Z\n' "$LG_C" > "$SWT/hdr"
cat "$SWT/hdr" >> "$WL"; cat "$SWT/hdr" >> "$LG_C"
expect_eq "LG7 a new line reading like the second header is cut right: the edge answers, and moves to the log's last line" \
  "0|bytes _log_edge $(( 2 * ($(wc -c < "$WL") - LG_Q) ))|$(lg_last)" "$(lg_mend /bin/bash 20)|$(grep '^bytes _log_edge' "$CT")|$(cat "$LG_C.edge")"

section "RUN-LOG"
# fails-when: run_log prints an address other than reader_log's, creates a file or directory, or answers a path for no plan.
. "${BIONIC_SCRIPTS_DIR}/tests/lib/resolve-roots.sh"
RL="$SWT/rl"; mkdir -p "$RL/.bionic/docs/plans/e" "$RL/.bionic/docs/incidents"
printf '# plan\n' > "$RL/.bionic/docs/plans/e/w.plan.md"; printf '# incident\n' > "$RL/.bionic/docs/incidents/i.plan.md"
RL_BEFORE="$(cd "$RL" && find . | sort | paste -sd' ' -)"
for RL_P in "$RL/.bionic/docs/plans/e/w.plan.md" "$RL/.bionic/docs/incidents/i.plan.md"; do
  RL_WANT="$(reader_log "$RL_P")"; RL_GOT="$(run_log "$RL_P")"; RL_RC=$?
  expect_nonempty "R-1 the address reader_log names for ${RL_P##*/} is not empty" "$RL_WANT"
  expect_eq "R-1 run_log names the path reader_log names for ${RL_P##*/}, returning 0" "$RL_WANT|0" "$RL_GOT|$RL_RC"
done
expect_eq "R-1 …and it creates nothing" "$RL_BEFORE" "$(cd "$RL" && find . | sort | paste -sd' ' -)"
RL_GOT="$(run_log "$RL/notes.txt")"; RL_RC=$?
expect_eq "R-2 run_log of a file that is no plan prints nothing and returns 1" "|1" "$RL_GOT|$RL_RC"
RL_GOT="$(run_log "")"; RL_RC=$?
expect_eq "R-2 run_log of no argument prints nothing and returns 1" "|1" "$RL_GOT|$RL_RC"
rm -rf "$SWT"

finish
